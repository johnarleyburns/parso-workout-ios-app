import Foundation

public struct PlanAwareWeeklyAccounting: Sendable, Equatable {
    public let completedSetsByGroup: [MuscleGroup: Double]
    public let plannedRemainingSetsByGroup: [MuscleGroup: Double]
    public let projectedSetsByGroup: [MuscleGroup: Double]
    public let plannedStrengthSessionCount: Int

    public init(completed: TrainingFacts, plannedStrengthSessions: [CoachSession]) {
        self.completedSetsByGroup = completed.weeklySetsByGroup
        self.plannedRemainingSetsByGroup = Self.plannedSetsByGroup(from: plannedStrengthSessions)
        self.projectedSetsByGroup = completedSetsByGroup
            .merging(plannedRemainingSetsByGroup) { $0 + $1 }
        self.plannedStrengthSessionCount = plannedStrengthSessions.filter { $0.kind == .strength }.count
    }

    public static func plannedSetsByGroup(from sessions: [CoachSession]) -> [MuscleGroup: Double] {
        plannedSetsByGroup(from: sessions.flatMap { session -> [CoachSession.RecommendedExercise] in
            guard session.kind == .strength else { return [] }
            return session.exercises ?? []
        })
    }

    public static func plannedSetsByGroup(from exercises: [CoachSession.RecommendedExercise]) -> [MuscleGroup: Double] {
        var result: [MuscleGroup: Double] = [:]
        for exercise in exercises {
            let sets = Double(max(1, exercise.sets ?? 3))
            for (group, weight) in credits(for: exercise) {
                result[group, default: 0] += sets * weight
            }
        }
        return result
    }

    /// The credit one planned set of this recommendation gives each muscle group.
    ///
    /// A recommendation carries only a name and (sometimes) a primary muscle list,
    /// so resolve it to a catalog template first — that is where the DB++ roles and
    /// volume eligibility live. Falls back to the recommendation's own muscles, then
    /// to a category guess from the name.
    static func credits(for exercise: CoachSession.RecommendedExercise) -> [MuscleGroup: Double] {
        if let template = ExerciseLibrary.byName[exercise.name.lowercased()] {
            return VolumeCredit.credits(for: template)
        }
        if !exercise.primaryMuscles.isEmpty {
            return VolumeCredit.credits(direct: MuscleGroup.canonicalize(exercise.primaryMuscles),
                                        indirect: [], volumeEligible: true)
        }
        if let category = ExerciseCategory.guess(fromName: exercise.name) {
            return VolumeCredit.credits(direct: MuscleGroup.defaults(forCategory: category),
                                        indirect: [], volumeEligible: true)
        }
        return [:]
    }
}

public enum PlanAwareInsightEngine {
    public static func run(completed facts: TrainingFacts,
                           plan: WeeklyPlan,
                           plannedStrengthSessions: [CoachSession],
                           unresolvedDeficits: [MuscleGroup: Double] = [:],
                           diagnostics: [PlanningDiagnostic] = [],
                           isBehindPlan: Bool = false,
                           now: Date = Date(),
                           isOverrideActive: Bool = false) -> [Insight] {
        let base = InsightEngine.run(facts)
        guard base.first?.kind != .coldStart else { return base }

        let accounting = PlanAwareWeeklyAccounting(completed: facts,
                                                   plannedStrengthSessions: plannedStrengthSessions)
        guard accounting.plannedStrengthSessionCount > 0 else {
            guard !unresolvedDeficits.isEmpty else { return base }
            let unresolvedGroups = Set(unresolvedDeficits.keys)
            let filtered = base.filter { insight in
                guard insight.kind == .volume,
                      insight.severity == .attention,
                      insight.title.localizedCaseInsensitiveContains("low"),
                      let group = insight.group else { return true }
                // Suppress for unresolved groups AND for groups with 0 completed
                // sets — the user can't address new muscle groups mid-week.
                if unresolvedGroups.contains(group) { return false }
                return (facts.weeklySetsByGroup[group] ?? 0) > 0
            }
            return ranked(filtered + unresolvedPlanningInsights(deficits: unresolvedDeficits,
                                                                diagnostics: diagnostics,
                                                                experience: facts.experience,
                                                                isOverrideActive: isOverrideActive))
        }

        let unresolvedGroups = Set(unresolvedDeficits.keys)
        let earlyWeek = isEarlyWeek(plan: plan, now: now)
        let filtered = base.compactMap { insight -> Insight? in
            guard insight.kind == .volume,
                  insight.severity == .attention,
                  let group = insight.group,
                  insight.title.localizedCaseInsensitiveContains("low") else {
                return insight
            }

            if unresolvedGroups.contains(group) {
                return nil
            }

            let completedSets = accounting.completedSetsByGroup[group] ?? 0
            let plannedSets = accounting.plannedRemainingSetsByGroup[group] ?? 0

            // When other deficits exist and this group has 0 completed sets, the
            // user cannot realistically add a new muscle group mid-week —
            // suppress the individual nag. The old aggregate fallback was
            // removed at owner request, so nothing repeats the nag elsewhere.
            if !unresolvedDeficits.isEmpty && completedSets == 0 {
                return nil
            }

            // A group with no completed work AND no planned remaining work
            // should not produce a per-group "low" nag. If the plan covers it
            // (projected >= MEV), the guard below already drops it.
            if completedSets == 0 && plannedSets == 0 {
                return nil
            }

            // Early-week proration: before day ~3, a group that has 0 completed
            // sets and no planned remaining work gets at most the projected
            // framing (which won't trigger here since plannedSets is 0). More
            // importantly, a group with planned remaining work gets the projected
            // framing instead of the bare "0/6 this week." This prevents the
            // Tuesday-morning "everything reads low" artifact from the
            // non-prorated Monday→now weekly window.
            if earlyWeek && completedSets == 0 && plannedSets > 0 {
                let projectedSets = completedSets + plannedSets
                let projectedZone = VolumeLandmarks.zone(sets: projectedSets, for: group,
                                                          experience: facts.experience)
                guard projectedZone == .belowMEV else { return nil }
                return projectedLowVolumeInsight(for: group,
                                                  completedSets: completedSets,
                                                  plannedSets: plannedSets,
                                                  projectedSets: projectedSets,
                                                  experience: facts.experience)
            }

            let projectedSets = accounting.projectedSetsByGroup[group] ?? 0
            let projectedZone = VolumeLandmarks.zone(sets: projectedSets,
                                                      for: group,
                                                      experience: facts.experience)
            guard projectedZone == .belowMEV else { return nil }

            guard plannedSets > 0 else { return insight }
            return projectedLowVolumeInsight(for: group,
                                              completedSets: accounting.completedSetsByGroup[group] ?? 0,
                                              plannedSets: plannedSets,
                                              projectedSets: projectedSets,
                                              experience: facts.experience)
        }

        let behind = behindPlanInsights(facts: facts, accounting: accounting,
                                        isBehindPlan: isBehindPlan, plan: plan, now: now)

        let resolved: Set<MuscleGroup>
        let resolvedSets: [MuscleGroup: Double]
        if unresolvedDeficits.isEmpty {
            resolved = Set(accounting.plannedRemainingSetsByGroup.keys)
            resolvedSets = accounting.plannedRemainingSetsByGroup
        } else {
            let plannedKeys = Set(accounting.plannedRemainingSetsByGroup.keys)
            let unresolvedKeys = Set(unresolvedDeficits.keys)
            resolved = plannedKeys.subtracting(unresolvedKeys)
                .intersection(Set(MuscleGroup.allCases))
            resolvedSets = resolved.reduce(into: [:]) { $0[$1] = accounting.plannedRemainingSetsByGroup[$1] ?? 0 }
        }

        let unresolved = unresolvedPlanningInsights(deficits: unresolvedDeficits,
                                                     diagnostics: diagnostics,
                                                     experience: facts.experience,
                                                     resolvedGroups: resolved,
                                                     resolvedSets: resolvedSets,
                                                     isOverrideActive: isOverrideActive)

        var result = filtered + behind + unresolved
        if isOverrideActive {
            result.append(overrideActiveInsight)
        }
        return ranked(result)
    }

    private static func projectedLowVolumeInsight(for group: MuscleGroup,
                                                  completedSets: Double,
                                                  plannedSets: Double,
                                                  projectedSets: Double,
                                                  experience: ExperienceLevel) -> Insight {
        let bands = VolumeLandmarks.bands(for: group, experience: experience)
        let name = group.displayName
        return Insight(
            id: "volume.\(group.rawValue)",
            kind: .volume,
            group: group,
            title: {
                #if os(Linux)
                "\(name) volume is projected low"
                #else
                String(localized: "\(name) volume is projected low", bundle: .module)
                #endif
            }(),
            message: {
                #if os(Linux)
                "\(name): \(Format.sets(completedSets)) done + \(Format.sets(plannedSets)) planned = \(Format.progress(done: projectedSets, target: bands.mev, unit: "sets")) this week."
                #else
                String(localized: "\(name): \(Format.sets(completedSets)) done + \(Format.sets(plannedSets)) planned = \(Format.progress(done: projectedSets, target: bands.mev, unit: "sets")) this week.", bundle: .module)
                #endif
            }(),
            detail: {
                #if os(Linux)
                "\(name) is projected for \(Format.sets(projectedSets)) sets this week after planned remaining work. Coach's starting range for your experience is ~\(Format.sets(bands.mev))–\(Format.sets(bands.mav)) sets/week, so the plan likely needs more \(name.lowercased()) work."
                #else
                String(localized: "\(name) is projected for \(Format.sets(projectedSets)) sets this week after planned remaining work. Coach's starting range for your experience is ~\(Format.sets(bands.mev))–\(Format.sets(bands.mav)) sets/week, so the plan likely needs more \(name.lowercased()) work.", bundle: .module)
                #endif
            }(),
            citation: CitationRegistry.volumeDoseResponse,
            severity: .attention)
    }

    private static func behindPlanInsights(facts: TrainingFacts,
                                           accounting: PlanAwareWeeklyAccounting,
                                           isBehindPlan: Bool,
                                           plan: WeeklyPlan,
                                           now: Date) -> [Insight] {
        guard isBehindPlan, lateEnoughForBehindPlan(plan: plan, now: now) else { return [] }
        var result: [Insight] = []
        for group in MuscleGroup.canonicalOrder {
            let completed = accounting.completedSetsByGroup[group] ?? 0
            let planned = accounting.plannedRemainingSetsByGroup[group] ?? 0
            let projected = accounting.projectedSetsByGroup[group] ?? completed
            guard planned > 0 else { continue }
            guard VolumeLandmarks.zone(sets: completed, for: group, experience: facts.experience) == .belowMEV else { continue }
            guard VolumeLandmarks.zone(sets: projected, for: group, experience: facts.experience) != .belowMEV else { continue }

            let name = group.displayName
            result.append(Insight(
                id: "behindPlan.\(group.rawValue)",
                kind: .volume,
                group: group,
                title: "\(name) is behind plan",
                message: {
                    #if os(Linux)
                    "\(name): \(Format.sets(completed)) done this week, \(Format.sets(planned)) planned remaining — do the planned sets to stay on target."
                    #else
                    String(localized: "\(name): \(Format.sets(completed)) done this week, \(Format.sets(planned)) planned remaining — do the planned sets to stay on target.", bundle: .module)
                    #endif
                }(),
                detail: {
                    #if os(Linux)
                    "The plan still projects enough \(name.lowercased()) work by week-end, but adherence is behind late in the week. Treat the remaining planned \(name.lowercased()) work as the priority before adding extra volume elsewhere."
                    #else
                    String(localized: "The plan still projects enough \(name.lowercased()) work by week-end, but adherence is behind late in the week. Treat the remaining planned \(name.lowercased()) work as the priority before adding extra volume elsewhere.", bundle: .module)
                    #endif
                }(),
                citation: CitationRegistry.volumeDoseResponse,
                severity: .attention))
        }
        return result
    }

    private static func unresolvedPlanningInsights(deficits: [MuscleGroup: Double],
                                                    diagnostics: [PlanningDiagnostic],
                                                    experience: ExperienceLevel,
                                                    resolvedGroups: Set<MuscleGroup> = [],
                                                    resolvedSets: [MuscleGroup: Double] = [:],
                                                    isOverrideActive: Bool = false) -> [Insight] {
        // Owner decision 2026-12-13: the aggregate "Some volume still needs
        // attention" observation is removed permanently. It duplicated the
        // actionable plan/gap surfaces and repeatedly nagged after the coach had
        // already done what fit safely. Keep the function boundary (and its
        // inputs) so callers do not need a second behavior branch, but never
        // produce this insight again. Per-part low-volume insights are separate
        // and remain governed by their own evidence checks.
        []
    }

    private static func lateEnoughForBehindPlan(plan: WeeklyPlan, now: Date) -> Bool {
        let cal = Calendar.current
        let weekStart = WeeklyStats.weekStart(now: plan.generatedAt)
        let today = cal.startOfDay(for: now)
        let elapsed = cal.dateComponents([.day], from: weekStart, to: today).day ?? 0
        return elapsed >= 3
    }

    private static func isEarlyWeek(plan: WeeklyPlan, now: Date) -> Bool {
        let cal = Calendar.current
        let weekStart = WeeklyStats.weekStart(now: plan.generatedAt)
        let today = cal.startOfDay(for: now)
        let elapsed = cal.dateComponents([.day], from: weekStart, to: today).day ?? 0
        return elapsed < 3
    }

    private static var overrideActiveInsight: Insight {
        Insight(
            id: "planning.overrideActive",
            kind: .volume,
            title: {
                #if os(Linux)
                "Planning past safe guardrails this week"
                #else
                String(localized: "Planning past safe guardrails this week", bundle: .module)
                #endif
            }(),
            message: {
                #if os(Linux)
                "At your request, Coach is planning past recovery eligibility and session-size limits until Sunday. Watch for performance drops."
                #else
                String(localized: "At your request, Coach is planning past recovery eligibility and session-size limits until Sunday. Watch for performance drops.", bundle: .module)
                #endif
            }(),
            detail: {
                #if os(Linux)
                "The productive-volume targets are evidence-informed starting points, not fixed laws. Individual response varies, and you always have the final say. But persistent overload without recovery impairs adaptation."
                #else
                String(localized: "The productive-volume targets are evidence-informed starting points, not fixed laws. Individual response varies, and you always have the final say. But persistent overload without recovery impairs adaptation.", bundle: .module)
                #endif
            }(),
            citation: CitationRegistry.volumeDoseResponse,
            severity: .info,
            action: .revertToSafePlan)
    }

    private static func ranked(_ insights: [Insight]) -> [Insight] {
        var seen = Set<String>()
        return insights
            .filter { seen.insert($0.id).inserted }
            .sorted { a, b in
                if a.severity != b.severity { return a.severity > b.severity }
                return a.id < b.id
            }
    }
}
