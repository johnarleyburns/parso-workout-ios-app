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
    /// Phone Home's Coach says context. It contains only the current or prior
    /// week's completed workout counts; Observations and plan facts are not
    /// supplied.
    static func weeklyHistory(_ history: HomeWeeklyCoachHistory) -> CoachSaysContext {
        CoachSaysContext(surface: .homeHistory,
                         facts: history.coachFacts,
                         refreshKey: history.refreshKey)
    }

    /// Progress and observation-oriented surfaces can still use Observations.
    static func observations(_ suggestions: [HomeSuggestion]) -> CoachSaysContext {
        let current = suggestions.prefix(5)
        let facts = current.map { "Observation — \($0.title): \($0.message)" }
        let refreshKey = current.map(\.sourceClaimKey).joined(separator: "|")
        return CoachSaysContext(surface: .observations, facts: facts,
                                refreshKey: refreshKey)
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

    static func strength(title: String,
                         elapsed: TimeInterval,
                         workingSets: Int,
                         exerciseCount: Int,
                         lastSet: String? = nil,
                         refreshKey: String = "") -> CoachSaysContext {
        var facts = [
            "Activity: Strength workout \(title).",
            "Elapsed: \(Format.duration(elapsed)).",
            "Working sets logged: \(workingSets).",
            "Exercises logged: \(exerciseCount).",
        ]
        if let lastSet, !lastSet.isEmpty {
            facts.append("Most recent set: \(lastSet).")
        }
        if workingSets == 0 {
            facts.append("No sets have been logged yet.")
        }
        return CoachSaysContext(surface: .strength, facts: facts,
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
        var highlight: CoachSaysHighlight?
        switch data.kind {
        case .strength:
            let recordLines = data.personalRecords.map {
                "\($0.exerciseName) \(Format.weight($0.weightKg, unit: unit)) × \($0.reps)"
            }
            if let first = recordLines.first {
                let all = recordLines.prefix(3).joined(separator: "; ")
                facts.insert("TOP HIGHLIGHT — New personal record: \(all).", at: 0)
                highlight = CoachSaysHighlight(text: first, kind: .personalRecord)
            }
            facts.append("Working sets: \(data.setCount).")
            facts.append("Total reps: \(data.totalReps).")
            if let volume = data.totalVolumeKg, volume > 0 {
                facts.append("Total volume: \(Format.weight(volume, unit: unit, decimals: 0)).")
            }
            let topLift = data.exercises.max(by: {
                ($0.topSetWeightKg ?? 0) < ($1.topSetWeightKg ?? 0)
            })
            if let top = topLift, let weight = top.topSetWeightKg, weight > 0 {
                let line = "\(top.name) at \(Format.weight(weight, unit: unit)) for \(top.reps.max() ?? 0) reps"
                facts.append("Heaviest set: \(line).")
                if highlight == nil {
                    highlight = CoachSaysHighlight(text: line, kind: .topLift)
                }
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
        return CoachSaysContext(surface: .summary, facts: facts, highlight: highlight)
    }

    // MARK: - Private formatting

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
