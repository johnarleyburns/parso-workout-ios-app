import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Builds the factual, privacy-safe context for each Coach says surface. Only
/// values already visible on screen are included; the model never sees notes,
/// health samples, identifiers, or free-form history. There is deliberately no
/// fallback copy here: if the model cannot answer, the UI says it is unavailable.
enum CoachSaysContexts {
    static func week(dashboard: HomeDashboardState,
                     plannedRemaining: Int,
                     completedWorkouts: Int,
                     plannedTitles: [String] = [],
                     todayPlannedTitle: String? = nil,
                     muscleGaps: [String] = [],
                     now: Date = Date()) -> CoachSaysContext {
        let strength = Int(dashboard.strength.completed.rounded())
        let strengthTarget = Int(dashboard.strength.target.rounded())
        let cardio = Int(dashboard.cardioDetail.moderateEquivalentMinutes.rounded())
        let cardioTarget = Int(dashboard.cardioDetail.targetMinutes.rounded())
        let weekStart = WeeklyStats.weekStart(now: now)
        let daysLeft = max(0, 7 - (Calendar.current.dateComponents(
            [.day], from: weekStart, to: now).day ?? 0))
        var facts = [
            "Training days left this week: \(daysLeft).",
            "Strength sets completed: \(strength) of \(strengthTarget) target.",
            "Moderate-equivalent cardio minutes: \(cardio) of \(cardioTarget) target.",
            "Workouts completed this week: \(completedWorkouts).",
            "Planned sessions remaining: \(plannedRemaining).",
        ]
        if strength >= strengthTarget && strengthTarget > 0 {
            facts.append("The weekly strength target is already met.")
        }
        if cardio >= cardioTarget && cardioTarget > 0 {
            facts.append("The weekly cardio target is already met.")
        }
        if let todayPlannedTitle {
            facts.append("Today's planned workout: \(todayPlannedTitle).")
        } else {
            facts.append("No workout is scheduled today.")
        }
        if !plannedTitles.isEmpty {
            facts.append("Remaining planned workouts: \(plannedTitles.prefix(4).joined(separator: ", ")).")
        }
        if !muscleGaps.isEmpty {
            facts.append("Muscle groups behind the 12-set weekly target: \(muscleGaps.prefix(3).joined(separator: ", ")).")
        }
        return CoachSaysContext(surface: .week, facts: facts)
    }

    static func plan(_ plan: EditablePlan,
                     unit: MeasurementUnitPreference) -> CoachSaysContext {
        let totalSets = plan.exercises.reduce(0) { $0 + $1.sets.count }
        var facts = [
            "Workout name: \(plan.title).",
            "Planned exercises: \(plan.exercises.count).",
            "Planned sets: \(totalSets).",
        ]
        if let style = plan.suggestedWorkoutStyle {
            facts.append("Workout style: \(style.displayName).")
        }
        if let why = plan.recommendationRationale?.whyWorkout,
           !why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            facts.append("Why this workout: \(why)")
        }
        for (index, exercise) in plan.exercises.prefix(5).enumerated() {
            facts.append("Exercise \(index + 1): \(exercise.name) — \(setPrescription(exercise.sets, unit: unit)).")
            if let rationale = plan.recommendationRationale?.rationale(for: exercise.name) {
                let why = [rationale.whyExercise, rationale.whySetRep]
                    .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    .joined(separator: " ")
                if !why.isEmpty {
                    facts.append("Why \(exercise.name): \(why)")
                }
            }
        }
        if plan.exercises.count > 5 {
            facts.append("Other exercises: \(plan.exercises.dropFirst(5).map(\.name).joined(separator: ", ")).")
        }
        return CoachSaysContext(surface: .plan, facts: facts)
    }

    static func strength(session: WorkoutSession,
                         contexts: [SessionRenderModel.ExerciseContext],
                         unit: MeasurementUnitPreference,
                         prHeadline: String?) -> CoachSaysContext {
        let ownerSets = session.orderedSets.filter {
            !$0.isWarmup && $0.isOwnerSet && $0.reps > 0
        }
        var facts = [
            "Workout: \(session.title.isEmpty ? "Workout" : session.title).",
            "Working sets completed: \(ownerSets.count).",
        ]

        if contexts.isEmpty {
            if let last = ownerSets.last {
                let load = last.usesBodyweight ? "bodyweight" : Format.weight(last.effectiveLoadKg, unit: unit)
                facts.append("Last completed set: \(last.reps) reps at \(load) on \(last.resolvedExerciseName ?? "the current exercise").")
            } else {
                facts.append("No sets logged yet.")
            }
            if let first = session.plannedExerciseNames.first {
                facts.append("First planned exercise: \(first).")
            }
            if session.plannedExerciseNames.count > 1 {
                facts.append("Planned exercises: \(session.plannedExerciseNames.joined(separator: ", ")).")
            }
        } else if let current = contexts.first(where: { !$0.pendingSets.isEmpty }) {
            let completedSets = current.sets.filter { !$0.isWarmup && $0.isOwnerSet }
            facts.append("Current exercise: \(current.name).")
            facts.append("Completed sets on \(current.name): \(completedSets.count).")
            facts.append("Remaining sets on \(current.name): \(current.pendingCount).")
            facts.append("Next set number on \(current.name): \(completedSets.count + 1) of \(completedSets.count + current.pendingCount).")

            if let next = current.pendingSets.first(where: { $0.performerID == nil })
                ?? current.pendingSets.first {
                facts.append("Next prescribed set: \(next.targetReps) reps, \(loadFact(next.targetWeightKg, unit: unit)).")
            }
            if let last = completedSets.last {
                let rpe = last.rpe.map { ", RPE \(String(format: "%.0f", $0))" } ?? ""
                facts.append("Last completed set: \(last.reps) reps at \(setLoadText(last, unit: unit))\(rpe).")
            }
            if let pr = completedSets.last(where: { $0.isAllTimePR }) {
                facts.append("All-time PR set on \(current.name): \(pr.reps) reps at \(setLoadText(pr, unit: unit)).")
            }

            let after = contexts
                .drop(while: { $0.exerciseID != current.exerciseID })
                .dropFirst()
                .first(where: { !$0.pendingSets.isEmpty })
            if let after {
                var nextFact = "Next exercise after \(current.name): \(after.name), \(after.pendingCount) sets remaining."
                if let next = after.pendingSets.first(where: { $0.performerID == nil })
                    ?? after.pendingSets.first {
                    nextFact += " First set: \(next.targetReps) reps, \(loadFact(next.targetWeightKg, unit: unit))."
                }
                facts.append(nextFact)
            } else {
                facts.append("\(current.name) is the last exercise with pending sets.")
            }
            if current.pendingCount == 0 {
                facts.append("All sets on \(current.name) are complete.")
            }
        } else {
            facts.append("All planned sets are complete.")
            facts.append("Exercises in this workout: \(contexts.count).")
            facts.append("Next action: finish the workout and review the summary.")
        }

        if let prHeadline, !prHeadline.isEmpty {
            facts.append("Personal record just achieved: \(prHeadline).")
        }
        return CoachSaysContext(
            surface: .strength,
            facts: facts,
            refreshKey: "\(ownerSets.count)-\(ownerSets.last?.completedAt.timeIntervalSince1970 ?? 0)")
    }

    static func cardio(title: String,
                       elapsed: TimeInterval,
                       distanceM: Double? = nil,
                       paceSecPerKm: Double? = nil,
                       round: Int? = nil,
                       totalRounds: Int? = nil,
                       phase: String? = nil,
                       phaseRemaining: TimeInterval? = nil,
                       overallRemaining: TimeInterval? = nil,
                       laps: Int? = nil,
                       targetLaps: Int? = nil,
                       refreshKey: String = "") -> CoachSaysContext {
        var facts = [
            "Activity: \(title).",
            "Elapsed: \(Format.duration(elapsed)).",
        ]
        if let distanceM, distanceM > 0 {
            facts.append("Distance: \(Format.distance(distanceM)).")
        }
        if let paceSecPerKm, paceSecPerKm > 0 {
            facts.append("Current pace: \(Format.duration(paceSecPerKm)) per km.")
        }
        if let round, let totalRounds {
            facts.append("Round \(round) of \(totalRounds).")
        }
        if let phase, !phase.isEmpty {
            facts.append("Current phase: \(phase).")
        }
        if let phaseRemaining, phaseRemaining > 0 {
            facts.append("Time left in this phase: \(Format.duration(phaseRemaining)).")
        }
        if let overallRemaining, overallRemaining > 0 {
            facts.append("Workout time left: \(Format.duration(overallRemaining)).")
        }
        if let laps, let targetLaps {
            facts.append("Laps: \(laps) of \(targetLaps).")
        }
        return CoachSaysContext(surface: .cardio, facts: facts, refreshKey: refreshKey)
    }

    static func summary(_ data: WorkoutSummaryData,
                        unit: MeasurementUnitPreference) -> CoachSaysContext {
        let minutes = max(0, Int(data.durationSec / 60))
        var facts = [
            "Workout: \(data.title).",
            "Type: \(data.kind == .strength ? "Strength" : "Cardio").",
            "Duration: \(minutes) minutes.",
        ]
        switch data.kind {
        case .strength:
            facts.append("Working sets: \(data.setCount).")
            facts.append("Total reps: \(data.totalReps).")
            if let volume = data.totalVolumeKg, volume > 0 {
                facts.append("Total volume: \(Format.weight(volume, unit: unit, decimals: 0)).")
            }
            if let top = data.exercises.max(by: {
                ($0.topSetWeightKg ?? 0) < ($1.topSetWeightKg ?? 0)
            }), let weight = top.topSetWeightKg, weight > 0 {
                facts.append("Heaviest set: \(top.name) at \(Format.weight(weight, unit: unit)) for \(top.reps.max() ?? 0) reps.")
            }
            if let mostSets = data.exercises.max(by: { $0.setCount < $1.setCount }) {
                facts.append("Most sets: \(mostSets.name) with \(mostSets.setCount) sets.")
            }
            for line in data.exercises.prefix(5) {
                facts.append(exerciseLineFact(line, unit: unit))
            }
            if data.exercises.isEmpty {
                facts.append("No exercises were logged.")
            }
        case .cardio:
            if let distanceM = data.distanceM, distanceM > 0 {
                facts.append("Distance: \(Format.distance(distanceM)).")
            }
            if let pace = data.paceSecPerKm, pace > 0 {
                facts.append("Average pace: \(Format.duration(pace)) per km.")
            }
            if let interval = data.interval {
                facts.append("Intervals: \(interval.completedRounds) of \(interval.rounds) rounds completed in \(interval.protocolName).")
            }
            if let laps = data.laps {
                facts.append("Laps: \(laps)\(data.targetLaps.map { " of \($0)" } ?? "").")
            }
            if let calories = data.calories, calories > 0 {
                facts.append("Active calories: \(Int(calories.rounded())) kcal.")
            }
        }
        return CoachSaysContext(surface: .summary, facts: facts)
    }

    // MARK: - Private formatting

    private static func setPrescription(_ sets: [EditableSet],
                                        unit: MeasurementUnitPreference) -> String {
        guard !sets.isEmpty else { return "no sets planned" }
        let reps = sets.map(\.targetReps)
        let repsText = Set(reps).count == 1
            ? "\(reps.count) sets of \(reps[0]) reps"
            : "reps \(reps.map(String.init).joined(separator: "/"))"
        let loads = sets.map(\.targetWeight)
        let loadText: String
        if sets.allSatisfy({ $0.loadMode == .bodyweight }) {
            loadText = "bodyweight"
        } else if let first = loads.first, let first,
                  Set(loads.compactMap { $0 }).count == 1 {
            loadText = "at \(Format.weight(first, unit: unit))"
        } else if loads.contains(where: { $0 != nil }) {
            let formatted = loads.map { value in
                value.map { Format.weight($0, unit: unit) } ?? "not set"
            }
            loadText = "loads \(formatted.joined(separator: ", "))"
        } else if let percent = sets.compactMap(\.oneRepMaxPercent).first {
            let value = percent <= 1 ? percent * 100 : percent
            loadText = "at \(Int(value.rounded()))% 1RM"
        } else {
            loadText = "load not set"
        }
        return "\(repsText), \(loadText)"
    }

    private static func exerciseLineFact(_ line: WorkoutSummaryData.ExerciseLine,
                                         unit: MeasurementUnitPreference) -> String {
        let reps = line.reps.isEmpty
            ? "no reps"
            : line.reps.map(String.init).joined(separator: "/")
        let load = line.usesBodyweight
            ? "bodyweight"
            : line.topSetWeightKg.map { Format.weight($0, unit: unit) }
                ?? "no load"
        return "\(line.name): \(line.setCount) sets; reps \(reps); top set \(load)."
    }

    private static func loadFact(_ kg: Double?, unit: MeasurementUnitPreference) -> String {
        guard let kg, kg > 0 else { return "no load prescribed" }
        return "prescribed load \(Format.weight(kg, unit: unit))"
    }

    private static func setLoadText(_ set: SessionRenderModel.SetDisplay,
                                    unit: MeasurementUnitPreference) -> String {
        set.usesBodyweight ? "bodyweight" : Format.weight(set.weight, unit: unit)
    }
}
