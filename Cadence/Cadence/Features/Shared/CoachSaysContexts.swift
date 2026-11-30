import Foundation
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Builds the factual, privacy-safe context for each Coach says surface. Only
/// values already visible on screen are included; the model never sees notes,
/// health samples, identifiers, or free-form history.
enum CoachSaysContexts {
    static func week(dashboard: HomeDashboardState,
                     plannedRemaining: Int,
                     completedWorkouts: Int) -> CoachSaysContext {
        let strength = Int(dashboard.strength.completed.rounded())
        let strengthTarget = Int(dashboard.strength.target.rounded())
        let cardio = Int(dashboard.cardioDetail.moderateEquivalentMinutes.rounded())
        let cardioTarget = Int(dashboard.cardioDetail.targetMinutes.rounded())
        let groupsAtTarget = dashboard.volume.filter { $0.isTracked && $0.sets >= 12 }.count
        var facts = [
            "Completed strength sets: \(strength) of \(strengthTarget) target.",
            "Moderate-equivalent cardio minutes: \(cardio) of \(cardioTarget) target.",
            "Workouts completed this week: \(completedWorkouts).",
            "Planned sessions remaining: \(plannedRemaining).",
            "Tracked muscle groups at or above the weekly target: \(groupsAtTarget).",
        ]
        if strength >= strengthTarget && strengthTarget > 0 {
            facts.append("The weekly strength target is already met.")
        }
        if cardio >= cardioTarget && cardioTarget > 0 {
            facts.append("The weekly cardio target is already met.")
        }
        let fallback: String
        if plannedRemaining > 0 {
            fallback = "You’ve logged \(completedWorkouts) this week, with \(plannedRemaining) still on the calendar. Finish the week strong."
        } else if strength >= strengthTarget && cardio >= cardioTarget {
            fallback = "You’ve hit both weekly targets. Recover well and keep the momentum."
        } else {
            fallback = "You’ve logged \(completedWorkouts) this week. One focused session can still move the week forward."
        }
        return CoachSaysContext(surface: .week, facts: facts, fallback: fallback)
    }

    static func plan(_ plan: EditablePlan) -> CoachSaysContext {
        let names = plan.exercises.map(\.name)
        let shown = names.prefix(4).joined(separator: ", ")
        var facts = [
            "Workout name: \(plan.title).",
            "Exercise count: \(names.count).",
            "Exercises: \(shown.isEmpty ? "none yet" : shown).",
            "Goal: build productive volume with controlled effort.",
        ]
        if let rationale = plan.recommendationRationale {
            facts.append("Why this session: \(rationale.whyWorkout)")
        }
        let fallback: String
        if let first = names.first {
            fallback = "This plan starts with \(first). Own the first set and let the session build."
        } else {
            fallback = "Add a movement to start shaping this session."
        }
        return CoachSaysContext(surface: .plan, facts: facts, fallback: fallback)
    }

    static func strength(session: WorkoutSession, prHeadline: String?) -> CoachSaysContext {
        let working = session.orderedSets.filter { !$0.isWarmup && $0.isOwnerSet && $0.reps > 0 }
        let last = working.last
        let exercise = last?.resolvedExerciseName ?? "your next movement"
        let sets = working.count
        var facts = [
            "Completed working sets: \(sets).",
            "Current exercise: \(exercise).",
        ]
        if let last {
            facts.append("Last set: \(last.reps) reps at \(String(format: "%.1f", last.effectiveLoadKg)) kg.")
        }
        if let prHeadline {
            facts.append("Personal record just achieved: \(prHeadline).")
        }
        let fallback: String
        if let prHeadline {
            fallback = "\(prHeadline). Take the win, reset your setup, and make the next set just as clean."
        } else if sets > 0 {
            fallback = "Working sets completed: \(sets). Stay controlled on \(exercise) and keep the next rep sharp."
        } else {
            fallback = "Start with a controlled first set. Clean reps now make the rest of the session easier to build on."
        }
        return CoachSaysContext(surface: .strength, facts: facts, fallback: fallback,
                                refreshKey: "\(sets)-\(last?.completedAt.timeIntervalSince1970 ?? 0)")
    }

    static func cardio(title: String,
                       elapsed: TimeInterval,
                       distanceM: Double? = nil,
                       paceSecPerKm: Double? = nil,
                       round: Int? = nil,
                       totalRounds: Int? = nil,
                       phase: String? = nil,
                       refreshKey: String = "") -> CoachSaysContext {
        let minutes = max(0, Int(elapsed / 60))
        var facts = [
            "Cardio activity: \(title).",
            "Elapsed minutes: \(minutes).",
        ]
        if let distanceM, distanceM > 0 {
            facts.append("Distance: \(String(format: "%.2f", distanceM / 1000)) km.")
        }
        if let paceSecPerKm, paceSecPerKm > 0 {
            let pace = Int(paceSecPerKm.rounded())
            facts.append("Current pace: \(pace / 60):\(String(format: "%02d", pace % 60)) per km.")
        }
        if let round, let totalRounds {
            facts.append("Round \(round) of \(totalRounds).")
        }
        if let phase { facts.append("Current phase: \(phase).") }
        let fallback: String
        if let round, let totalRounds {
            fallback = "Round \(round) of \(totalRounds). Stay sharp through this phase — the next one is yours."
        } else if minutes > 0 {
            fallback = "Elapsed: \(minutes) minutes. Settle into a rhythm you can repeat and keep the effort smooth."
        } else {
            fallback = "Ease into the first few minutes. Find a rhythm you can hold and build from there."
        }
        return CoachSaysContext(surface: .cardio, facts: facts, fallback: fallback,
                                refreshKey: refreshKey)
    }

    static func summary(_ data: WorkoutSummaryData) -> CoachSaysContext {
        let minutes = max(0, Int(data.durationSec / 60))
        var facts = [
            "Completed \(data.kind == .strength ? "strength" : "cardio") workout: \(data.title).",
            "Duration: \(minutes) minutes.",
        ]
        let fallback: String
        switch data.kind {
        case .strength:
            facts.append("Working sets: \(data.setCount).")
            if let volume = data.totalVolumeKg, volume > 0 {
                facts.append("Total volume: \(String(format: "%.0f", volume)) kg.")
            }
            if let top = data.exercises.max(by: { ($0.topSetWeightKg ?? 0) < ($1.topSetWeightKg ?? 0) }),
               let weight = top.topSetWeightKg, weight > 0 {
                facts.append("Heaviest set: \(top.name) at \(String(format: "%.1f", weight)) kg.")
            }
            fallback = "Working sets completed: \(data.setCount). You put in \(minutes) minutes. Recover well — that work counts."
        case .cardio:
            if let distanceM = data.distanceM, distanceM > 0 {
                facts.append("Distance: \(String(format: "%.2f", distanceM / 1000)) km.")
            }
            if let pace = data.paceSecPerKm, pace > 0 {
                let seconds = Int(pace.rounded())
                facts.append("Average pace: \(seconds / 60):\(String(format: "%02d", seconds % 60)) per km.")
            }
            if let interval = data.interval {
                facts.append("Intervals completed: \(interval.completedRounds) of \(interval.rounds).")
            }
            fallback = "You put in \(minutes) minutes of \(data.title). Good work — refuel and recover for the next one."
        }
        return CoachSaysContext(surface: .summary, facts: facts, fallback: fallback)
    }
}
