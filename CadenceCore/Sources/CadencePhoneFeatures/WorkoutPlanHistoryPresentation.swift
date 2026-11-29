import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The Workout Plan row's expanded "Last time" line, formatted from the same
/// canonical-kg history the plan already uses to seed loads. Kept value-only so
/// the line is testable without SwiftData or a view.
public enum WorkoutPlanHistoryPresentation {
    public static func lastTimeLine(_ history: PartnerPlanResolver.ExerciseHistory,
                                    isBodyweight: Bool,
                                    unit: MeasurementUnitPreference) -> String? {
        let sets = history.lastSets
        guard !sets.isEmpty else { return nil }
        return sets.map { set in
            if isBodyweight {
                guard set.weightKg > 0 else {
                    return "BW × \(set.reps)"
                }
                return "BW + \(Format.weightValue(set.weightKg, unit: unit)) \(unit.abbreviation) × \(set.reps)"
            }
            guard set.weightKg > 0 else {
                return "— × \(set.reps)"
            }
            return "\(Format.weightValue(set.weightKg, unit: unit)) \(unit.abbreviation) × \(set.reps)"
        }
        .joined(separator: "  ·  ")
    }
}
