import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchExerciseSwapTarget: Identifiable, Equatable {
    let name: String
    var id: String { name }
}

/// Pick a replacement for one exercise in the pre-workout Strength review.
/// Reuses the shared search-first picker; the parent keeps the plan order.
struct WatchPreviewSwapExerciseView: View {
    let targetName: String
    let existingNames: [String]
    let onSwap: (String) -> WatchExerciseAddResult
    let onBack: () -> Void
    @Environment(\.modelContext) private var context

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Swap \(targetName.localizedExerciseName)")
                .font(WatchType.captionSemibold)
                .foregroundStyle(WatchTone.secondary)
                .padding(.horizontal, 8)
            WatchAddExercisePicker(
                existingNames: existingNames,
                activeWorkingSets: [],
                onAddCatalog: { entry in onSwap(entry.name) },
                onAddSuggested: { _, entry in onSwap(entry.name) },
                onCreateCustom: { name, attribution in
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty, attribution.hasPrimaryMuscle,
                          let exercise = try? context.findOrCreateExercise(
                            named: trimmed,
                            category: WatchCustomExerciseDefinition.category(for: attribution.primary),
                            primaryMuscles: attribution.primaryIDs,
                            secondaryMuscles: attribution.secondaryIDs)
                    else { return .unavailable(name: trimmed) }
                    return onSwap(exercise.name)
                },
                onBack: onBack,
                onAdded: {})
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }
}
