import Foundation
import CadenceCore
import CadenceWorkoutFeatures

extension ExercisePickerView {
    func muscleSubtitle(_ ex: ExerciseCatalogEntry) -> String? {
        var parts: [String] = []
        if let eq = ex.equipmentValue { parts.append(eq.displayName) }
        // Primary muscles, largest-first by the shared canonical order. No
        // percentages: the catalog does not measure per-muscle contribution,
        // and an equal-share "focus" percent read like a bug on compound lifts.
        let groups = MuscleGroup.sorted(ex.primaryMuscleGroups.isEmpty
            ? ex.summaryMuscleGroups
            : ex.primaryMuscleGroups)
        if !groups.isEmpty {
            parts.append(groups.prefix(3).map(\.displayName).joined(separator: " · "))
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
