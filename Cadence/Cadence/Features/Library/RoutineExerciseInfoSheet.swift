import SwiftUI
import SwiftData
import CadenceCore

/// Resolves a routine movement to the local exercise catalog and shows the
/// same read-only detail page Find uses, including the larger demonstration
/// photos and full instructions. The routine page can therefore offer an info
/// button without knowing which surface presented it.
struct RoutineExerciseInfoSheet: View {
    let movement: String

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]

    private var exercise: Exercise? {
        if let template = ExerciseLibrary.template(matching: movement) {
            if let sourceID = template.sourceExerciseID,
               let match = exercises.first(where: { $0.sourceExerciseID == sourceID }) {
                return match
            }
            if let match = exercises.first(where: {
                $0.name.caseInsensitiveCompare(template.name) == .orderedSame
            }) {
                return match
            }
        }
        return exercises.first { $0.name.caseInsensitiveCompare(movement) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let exercise {
                    ExerciseDetailView(exercise: exercise)
                } else {
                    ContentUnavailableView(
                        "Exercise unavailable",
                        systemImage: "exclamationmark.triangle",
                        description: Text("This exercise is no longer available in the local catalog. Return and try again."))
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                        .accessibilityIdentifier("routine.exerciseInfo.close")
                }
            }
        }
        .accessibilityIdentifier("routine.exerciseInfo")
        .cadenceSheetChrome()
    }
}
