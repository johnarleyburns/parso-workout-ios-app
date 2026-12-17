import CadenceFeatures
import Foundation
import CadenceCore

/// One routine offered by Watch Strength > Routines. Built-in routines come
/// from the bundled DB++ routine library; custom routines are mirrored from
/// the phone. Both use the same `WatchLiftLaunch` the review screen expects.
public struct WatchStrengthRoutine: Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let exerciseCount: Int
    public let isCustom: Bool
    public let launch: WatchLiftLaunch

    public init(id: String, name: String, exerciseCount: Int, isCustom: Bool,
                launch: WatchLiftLaunch) {
        self.id = id
        self.name = name
        self.exerciseCount = exerciseCount
        self.isCustom = isCustom
        self.launch = launch
    }
}

public enum WatchStrengthRoutines {
    public static func builtIn(plans: [WorkoutPlan] = StrengthPresets.all.isEmpty
                                         ? [StrengthPresets.fallback] : StrengthPresets.all) -> [WatchStrengthRoutine] {
        plans.map { plan in
            WatchStrengthRoutine(id: "builtin-\(plan.id)", name: plan.name,
                                 exerciseCount: plan.movementNames.count,
                                 isCustom: false, launch: launch(from: plan))
        }
    }

    public static func custom(plan: WorkoutPlan, id: UUID) -> WatchStrengthRoutine {
        WatchStrengthRoutine(id: "custom-\(id.uuidString)", name: plan.name,
                             exerciseCount: plan.movementNames.count,
                             isCustom: true, launch: launch(from: plan))
    }

    /// Converts a phone-authored or built-in `WorkoutPlan` into the exact
    /// launch value `WatchStrengthPreview` reviews and `WatchStrengthView`
    /// starts. Prescriptions keep each movement's target sets and reps.
    public static func launch(from plan: WorkoutPlan) -> WatchLiftLaunch {
        let names = plan.movementNames
        let ladder = plan.repLadder ?? []
        let prescriptions = names.map { name -> PlannedExercisePrescription in
            let items = plan.items.filter {
                $0.movement.caseInsensitiveCompare(name) == .orderedSame
            }
            var sets: [PlannedSetPrescription] = []
            for item in items {
                let count = max(1, item.targetSets ?? (ladder.isEmpty ? 3 : ladder.count))
                for index in 0..<count {
                    let fallback = index < ladder.count ? ladder[index] : (ladder.last ?? 8)
                    let reps = item.reps ?? fallback
                    sets.append(PlannedSetPrescription(targetReps: max(1, reps)))
                }
            }
            if sets.isEmpty {
                sets = (ladder.isEmpty ? [8] : ladder).map {
                    PlannedSetPrescription(targetReps: max(1, $0))
                }
            }
            return PlannedExercisePrescription(exerciseName: name, sets: sets)
        }
        let effectiveLadder = ladder.isEmpty
            ? (prescriptions.first?.sets.map(\.targetReps) ?? [])
            : ladder
        let payload = WatchPlanPayload(
            title: plan.name,
            strength: .init(exerciseNames: names, repLadder: effectiveLadder,
                            prescriptions: prescriptions))
        return WatchLiftLaunch(title: plan.name, exerciseNames: names,
                               repLadder: effectiveLadder, planPayload: payload)
    }
}
