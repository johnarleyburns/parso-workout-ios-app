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
                     lastWeekPRs: [String] = [],
                     recentPRs: [String] = [],
                     progressTrends: [String] = [],
                     lastWeekHighlights: [String] = [],
                     consistencyLine: String? = nil,
                     now: Date = Date()) -> CoachSaysContext {
        let strength = Int(dashboard.strength.completed.rounded())
        let strengthTarget = Int(dashboard.strength.target.rounded())
        let cardio = Int(dashboard.cardioDetail.moderateEquivalentMinutes.rounded())
        let cardioTarget = Int(dashboard.cardioDetail.targetMinutes.rounded())
        let weekStart = WeeklyStats.weekStart(now: now)
        let daysLeft = max(0, 7 - (Calendar.current.dateComponents(
            [.day], from: weekStart, to: now).day ?? 0))

        var facts: [String] = []
        // Lead with recent progress so the message is not a zero-filled status
        // report at the start of a new week.
        if !lastWeekPRs.isEmpty {
            facts.append("Recent PRs from last week: \(lastWeekPRs.prefix(2).joined(separator: "; ")).")
        }
        if !recentPRs.isEmpty {
            facts.append("PRs already achieved this week: \(recentPRs.prefix(2).joined(separator: "; ")).")
        }
        if !progressTrends.isEmpty {
            facts.append("Progress trends from the last 12 weeks: \(progressTrends.prefix(3).joined(separator: "; ")).")
        }
        if !lastWeekHighlights.isEmpty {
            facts.append("Highlights from last week: \(lastWeekHighlights.prefix(3).joined(separator: "; ")).")
        }
        if let consistencyLine, !consistencyLine.isEmpty {
            facts.append(consistencyLine)
        }
        if lastWeekPRs.isEmpty, recentPRs.isEmpty,
           progressTrends.isEmpty, lastWeekHighlights.isEmpty {
            facts.append("No PRs or cardio highlights are available in the last 12 weeks.")
        }

        facts.append("Training days left this week: \(daysLeft).")
        if strength > 0 {
            facts.append("Strength sets completed: \(strength) of \(strengthTarget) target.")
        }
        if cardio > 0 {
            facts.append("Moderate-equivalent cardio minutes: \(cardio) of \(cardioTarget) target.")
        }
        if completedWorkouts > 0 {
            facts.append("Workouts completed this week: \(completedWorkouts).")
        }
        facts.append("Planned sessions remaining: \(plannedRemaining).")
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
        let allReps = plan.exercises.flatMap { $0.sets.map(\.targetReps) }
        let allLoads = plan.exercises.flatMap { $0.sets.compactMap(\.targetWeight) }
        let totalVolume = plan.exercises.reduce(0.0) { total, exercise in
            total + exercise.sets.reduce(0.0) { sum, set in
                sum + (set.targetWeight ?? 0) * Double(set.targetReps)
            }
        }
        let categories = plan.exercises.compactMap {
            ExerciseLibrary.template(matching: $0.name)?.category
        }
        let categoryCounts = Dictionary(grouping: categories, by: { $0 })
            .map { "\($0.key.displayName) \($0.value.count)" }
            .sorted()

        var facts = [
            "Workout name: \(plan.title).",
            "Planned exercises: \(plan.exercises.count) across \(totalSets) sets.",
        ]
        if !plan.exercises.isEmpty {
            let lines = plan.exercises.prefix(8).map {
                "\($0.name) — \(setPrescription($0.sets, unit: unit))"
            }
            facts.append("All planned exercises: \(lines.joined(separator: "; ")).")
        } else {
            facts.append("No exercises are planned yet.")
        }
        if !categoryCounts.isEmpty {
            facts.append("Exercise mix: \(categoryCounts.joined(separator: ", ")).")
        }
        if let lowReps = allReps.min(), let highReps = allReps.max() {
            facts.append("Rep range: \(lowReps)–\(highReps) reps per set.")
        }
        if let lowLoad = allLoads.min(), let highLoad = allLoads.max() {
            facts.append("Load range: \(Format.weight(lowLoad, unit: unit))–\(Format.weight(highLoad, unit: unit)).")
        }
        if totalVolume > 0 {
            facts.append("Total planned volume: \(Format.weight(totalVolume, unit: unit, decimals: 0)).")
        }
        if let style = plan.suggestedWorkoutStyle {
            facts.append("Workout style: \(style.displayName).")
        }
        if let why = plan.recommendationRationale?.whyWorkout,
           !why.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            facts.append("Why this whole workout: \(why)")
        }
        return CoachSaysContext(surface: .plan, facts: facts)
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
        return CoachSaysContext(surface: .cardio, facts: facts,
                                refreshKey: refreshKey, cacheKeyUsesFacts: false)
    }

    static func summary(_ data: WorkoutSummaryData,
                        unit: MeasurementUnitPreference) -> CoachSaysContext {
        let minutes = max(0, Int(data.durationSec / 60))
        var facts = [
            "Completed workout: \(data.title).",
            "Type: \(data.kind == .strength ? "Strength" : "Cardio").",
            "Duration: \(minutes) minutes.",
            "Status: the workout is finished. Do not give next-set or next-phase instructions.",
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
            facts.append("Exercises logged: \(data.exercises.count).")
            for line in data.exercises.prefix(8) {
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

}
