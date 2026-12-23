import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Set-editor defaults and history resolution. Split out of
/// `SessionView+State.swift` to keep the view under the test-pyramid's LOC cap.
extension SessionView {
    /// Cache-shaped history for a planned-only movement, built from one
    /// last-session fetch. This keeps the first "＋" off the multi-scan path.
    private static func fallbackPerformerContext(
        performerID: UUID?,
        name: String,
        sets: [SetEntry],
        generalLadders: [[Int]]
    ) -> SessionRenderModel.PerformerContext? {
        guard !sets.isEmpty else { return nil }
        let working = sets.filter { !$0.isWarmup && $0.reps > 0 }
        return SessionRenderModel.PerformerContext(
            performerID: performerID,
            label: name,
            isMe: performerID == nil,
            lastTimeSets: sets.map {
                SessionRenderModel.SetDisplay(
                    setID: $0.id, weight: $0.weight, reps: $0.reps,
                    rpe: $0.rpe, isWarmup: $0.isWarmup,
                    usesBodyweight: $0.usesBodyweight,
                    isOwnerSet: $0.isOwnerSet,
                    performedBy: nil, isAllTimePR: false)
            },
            pr: nil,
            prRuleName: "",
            priorSamples: working.map(SetSample.from),
            firstWorkingWeightKg: working.first(where: { $0.weight > 0 })?.weight,
            repLadders: working.isEmpty ? [] : [working.map(\.reps)],
            generalRepLadders: generalLadders,
            lastPriorWorkingSet: working.last.map(SetSample.from))
    }

    /// One row per roster member: what THEIR next set on this exercise should be,
    /// plus their own prior-session and this-session history so the editor's
    /// History card re-derives when the selected performer changes (2026-08-19 #2,
    /// 2026-08-20 issue 3).
    func performerDefaults(for exercise: Exercise,
                           sessionSets: [SetEntry]? = nil) -> [InlineEditorConfig.PerformerDefault] {
        let sets = sessionSets ?? session.orderedSets
        let ctx = cache.state.contexts.first { $0.exerciseID == exercise.id }
        return rosterEntries.map { entry in
            let performerID = entry.isMe ? nil : entry.personID
            let cached = ctx?.performerContexts.first { $0.performerID == performerID }
            let person = performerID.flatMap(people(for:))
            // The render cache already carries this performer's last sets,
            // ladders and samples. Never synchronously scan workout history
            // here: opening the set editor must present immediately even if the
            // async render cache has not filled yet. The cache supplies history
            // on the next open; the history sheet remains the explicit lookup.
            let pc = cached ?? Self.fallbackPerformerContext(
                performerID: performerID,
                name: performerID == nil ? String(localized: "Me") : (person?.name ?? String(localized: "Partner")),
                sets: [],
                generalLadders: generalRepLadders[SessionRenderModel.performerKey(performerID)] ?? [])
            let performerSets = loggedSets(in: sets, for: exercise, performerID: performerID)
            let logged = performerSets.map(\.reps)
            let resolved = resolvedSet(for: exercise, setIndex: logged.count,
                                       performerID: performerID, cachedPerformer: pc,
                                       sessionSets: sets)
            let historySamples = pc?.priorSamples ?? []
            // Reconcile exact same-rep history before applying any estimate or
            // plate rounding; this matters for cable stacks and machines whose
            // loads are not plate increments.
            let exactRepositoryWeight = SessionViewModel.exactHistoricalWeight(
                targetReps: resolved.reps, history: historySamples)
            let lanePlan: [PlannedSetPrescription]
            if let explicit = session.explicitPlannedSets(forPerformerID: performerID,
                                                          exerciseName: exercise.name) {
                lanePlan = explicit
            } else if performerID == nil {
                lanePlan = session.plannedPrescriptions(forPerformerID: nil)
                    .first { $0.exerciseName.caseInsensitiveCompare(exercise.name) == .orderedSame }?
                    .sets ?? []
            } else {
                lanePlan = []
            }
            let explicitLane = lanePlan.filter { !$0.isWarmup && $0.kind != .warmup }
            let lastWorking = performerSets.last?.weight
            // Ramp rows keep their own target; a flat prescription carries a
            // deliberate change forward; a warm-up never leaks into this default.
            let policyWeight = QuickLogPolicy.preferredWeight(for: .init(
                plannedTargetsKg: explicitLane.isEmpty
                    ? [] : explicitLane.map(\.targetWeightKg),
                completedOfKind: explicitLane.isEmpty ? 0 : logged.count,
                targetReps: resolved.reps,
                lastWorkingWeightKg: lastWorking,
                resolvedDefaultKg: exactRepositoryWeight ?? resolved.weightKg,
                isWarmup: false))
            let defaultWeight = policyWeight
                ?? exactRepositoryWeight ?? resolved.weightKg
            let weightBasis: PerformerSetPlanner.WeightBasis = exactRepositoryWeight != nil
                ? .exactHistory : resolved.weightBasis
            let roundedWeightKg = defaultWeight.map {
                SessionViewModel.roundedInferredWeightKg($0, unit: settings.unit,
                                                         basis: weightBasis)
            }
            // Plans and history samples store the effective total (bar +
            // plates); the current-session/prior-history fallbacks are already
            // the entered plate load. The live set card accepts plate load plus
            // bar separately.
            let usesEffectiveHistory: Bool
            switch weightBasis {
            case .explicitPlan, .ownerPlan, .lastWorkingSet, .exactHistory, .estimatedHistory:
                usesEffectiveHistory = true
            case .currentSession, .priorHistory, .none:
                usesEffectiveHistory = false
            }
            let weightKg = roundedWeightKg.map { value in
                guard exercise.resolvedLoadAccountingMode == .barbell,
                      usesEffectiveHistory else { return value }
                return max(0, value - exercise.effectiveDefaultBarWeightKg)
            }
            let lastTime = pc.flatMap {
                SessionRenderModel.lastTimeSegment(
                    label: $0.label, sets: $0.lastTimeSets, unit: settings.unit)
            }
            let lastSet = SetHistoryText.lastSetThisSession(performerSets.last, unit: settings.unit)
            return InlineEditorConfig.PerformerDefault(
                performerID: performerID,
                reps: WorkoutEntryPreference.reps(in: session, performerID: performerID) ?? resolved.reps, weightKg: weightKg,
                weight: weightKg.map { Format.weightValue($0, unit: settings.unit) } ?? "",
                weightSourceText: weightSourceText(for: weightBasis,
                                                   performerID: performerID,
                                                   exerciseName: exercise.name),
                lastTimeText: lastTime, lastSetThisSession: lastSet)
        }
    }

    func loggedSets(for exercise: Exercise, performerID: UUID?) -> [SetEntry] {
        loggedSets(in: session.orderedSets, for: exercise, performerID: performerID)
    }

    func loggedSets(in sets: [SetEntry], for exercise: Exercise,
                    performerID: UUID?) -> [SetEntry] {
        sets.filter { $0.exercise?.id == exercise.id && !$0.isWarmup && setPerformedBy($0, performerID: performerID) }
            .sorted { $0.order < $1.order }
    }

    func loggedReps(for exercise: Exercise, performerID: UUID?) -> [Int] {
        loggedSets(for: exercise, performerID: performerID).map(\.reps)
    }

    /// The single resolution path shared with the session's pending rows, so the
    /// editor can never disagree with the row the user tapped to open it.
    func resolvedSet(for exercise: Exercise, setIndex: Int,
                     performerID: UUID?,
                     cachedPerformer: SessionRenderModel.PerformerContext? = nil,
                     sessionSets: [SetEntry]? = nil) -> PerformerSetPlanner.Resolved {
        let sets = sessionSets ?? session.orderedSets
        let explicit = session.explicitPlannedSets(forPerformerID: performerID,
                                                   exerciseName: exercise.name)
        // A movement added ad-hoc (e.g. via "Add Exercise") has no explicit plan
        // entry, but it still follows the live workout's Rep Scheme; its own
        // history supplies the load. See SessionViewModel.ownerPlanContext.
        let ownerContext = SessionViewModel.ownerPlanContext(session: session,
                                                             exerciseName: exercise.name)
        var history = cache.state.performerHistory(forExerciseID: exercise.id, performerID: performerID)
        if let cachedPerformer,
           history.repLadders.isEmpty,
           history.weightSamples.isEmpty,
           history.firstWorkingWeightKg == nil,
           history.lastPriorWorkingSet == nil {
            // Planned-only context built from the one last-session fetch above.
            history = PerformerSetPlanner.History(
                repLadders: cachedPerformer.repLadders,
                generalRepLadders: cachedPerformer.generalRepLadders,
                firstWorkingWeightKg: cachedPerformer.firstWorkingWeightKg,
                weightSamples: cachedPerformer.priorSamples,
                lastPriorWorkingSet: cachedPerformer.lastPriorWorkingSet)
        }
        // Logged exercises already have complete performer history in the render
        // cache. Never synchronously scan the repository here: the first "+"
        // used to block the main actor on several history fetches before the
        // sheet could appear. The async render cache fills history on the next
        // open, and planned/ad-hoc defaults remain usable immediately.
        let loggedThisSession = loggedSets(in: sets, for: exercise, performerID: performerID)
        history.repsLoggedThisSession = loggedThisSession.map(\.reps)
        history.lastWeightThisSessionKg = loggedThisSession.last?.weight
        // What they lifted for this movement *today* is a better starting load
        // than what they opened with last time.
        if let last = SessionViewModel.lastSessionWeight(sets: sets, exercise: exercise,
                                                         performerID: performerID) {
            history.firstWorkingWeightKg = last
        }
        return PerformerSetPlanner.resolve(
            setIndex: setIndex,
            performerPlan: explicit,
            ownerPlan: ownerContext.ownerPlan,
            ownerLadder: ownerContext.ownerLadder,
            isOwner: performerID == nil,
            history: history,
            formula: settings.formula)
    }

    private func weightSourceText(for basis: PerformerSetPlanner.WeightBasis,
                                  performerID: UUID?, exerciseName: String) -> String? {
        let performer = performerID.flatMap(people(for:))?.name
        switch basis {
        case .explicitPlan:
            guard performerID != nil, let performer else { return String(localized: "From your workout plan") }
            return String(localized: "From \(performer)’s workout plan")
        case .ownerPlan:
            return String(localized: "From the workout plan")
        case .currentSession:
            return String(localized: "Same load as your previous set today")
        case .lastWorkingSet:
            guard let performer else {
                return String(localized: "Using your last \(exerciseName) working set · exact load")
            }
            return String(localized: "Using \(performer)’s last \(exerciseName) working set · exact load")
        case .exactHistory:
            guard let performer else {
                return String(localized: "Matched your previous \(exerciseName) set · exact historical load")
            }
            return String(localized: "Matched \(performer)’s previous \(exerciseName) set · exact historical load")
        case .estimatedHistory:
            return WeightSuggestionCopy.source(performerName: performer, exercise: exerciseName)
        case .priorHistory:
            guard let performer else {
                return String(localized: "From your previous \(exerciseName) history · exact historical load")
            }
            return String(localized: "From \(performer)’s previous \(exerciseName) history · exact historical load")
        case .none:
            return nil
        }
    }

}
