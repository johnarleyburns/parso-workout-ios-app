import CadenceFeatures
import CadenceCore
import Foundation

/// The "Plan:" line for an expanded exercise. Mirrors the plan editor's compact
/// set language (`60×8`, `BW×12`, `—×10`) so the plan and live workout agree.
public enum WorkoutPlanPrescriptionFormatting {
    public static func line(_ sets: [PlannedSetPrescription],
                            exerciseName: String,
                            unit: MeasurementUnitPreference) -> String? {
        guard !sets.isEmpty else { return nil }
        let isBodyweight = ExerciseLoading.isBodyweight(named: exerciseName)
        return sets.map { set in
            if let weight = set.targetWeightKg {
                return "\(Format.weightValue(weight, unit: unit))×\(set.targetReps)"
            }
            return isBodyweight ? "BW×\(set.targetReps)" : "—×\(set.targetReps)"
        }
        .joined(separator: "  ·  ")
    }
}
