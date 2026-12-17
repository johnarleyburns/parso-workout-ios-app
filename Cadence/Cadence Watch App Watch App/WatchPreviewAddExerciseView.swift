import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Pre-start Add Exercise; reuses the search-first picker and appends on tap.
struct WatchPreviewAddExerciseView: View {
    @Binding var existingNames: [String]
    @Binding var addedPrescriptions: [String: PlannedExercisePrescription]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    var body: some View {
        WatchAddExercisePicker(
            existingNames: existingNames,
            activeWorkingSets: [],
            onAddCatalog: { entry in
                add(name: entry.name)
            },
            onAddSuggested: { exercise, entry in
                let result = add(name: entry.name)
                if case .added = result {
                    addedPrescriptions[entry.name] = PlannedExercisePrescription(
                        exerciseName: entry.name,
                        sets: (0..<max(1, exercise.plannedSets)).map { _ in
                            PlannedSetPrescription(targetReps: exercise.repRange.lowerBound)
                        })
                }
                return result
            },
            onCreateCustom: { name, attribution in
                addCustom(name: name, attribution: attribution)
            },
            onBack: { dismiss() },
            onAdded: { dismiss() })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func add(name: String) -> WatchExerciseAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .unavailable(name: trimmed) }
        guard !existingNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame })
        else { return .alreadyPresent(name: trimmed) }
        existingNames.append(trimmed)
        return .added(name: trimmed)
    }

    private func addCustom(name: String,
                           attribution: WatchCustomExerciseMuscleAttribution) -> WatchExerciseAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, attribution.hasPrimaryMuscle,
              let exercise = try? context.findOrCreateExercise(named: trimmed,
                category: WatchCustomExerciseDefinition.category(for: attribution.primary),
                primaryMuscles: attribution.primaryIDs,
                secondaryMuscles: attribution.secondaryIDs) else { return .unavailable(name: trimmed) }
        guard !existingNames.contains(where: { $0.caseInsensitiveCompare(exercise.name) == .orderedSame })
        else { return .alreadyPresent(name: exercise.name) }
        existingNames.append(exercise.name)
        return .added(name: exercise.name)
    }
}
