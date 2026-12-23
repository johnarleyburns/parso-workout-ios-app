import SwiftUI
import SwiftData
import CadenceCore

/// Exercise detail: both photos, every step in source order, muscles,
/// equipment and the related note/progress links. Phone-only source links stay
/// off Watch.
struct WatchSuggestedExerciseInfoView: View {
    let name: String
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var exercise: Exercise?
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let exercise {
                    WatchExerciseDetailContent(exercise: exercise)
                } else if loaded {
                    Text("Exercise details unavailable. Sync your library and try again.")
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ProgressView("Loading details…")
                        .frame(maxWidth: .infinity)
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchSuggestedExerciseInfo.dismiss")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: exercise?.name.localizedExerciseName ?? name)
        .task(id: name) {
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
            descriptor.fetchLimit = 1
            if let exact = (try? context.fetch(descriptor))?.first {
                exercise = exact
                loaded = true
                return
            }
            let key = ExerciseLibrary.dedupKey(name)
            let container = context.container
            let matchedName = await Task.detached(priority: .userInitiated) {
                let bg = ModelContext(container)
                return (try? WorkoutRepository.allExercises(bg))?.first {
                    ExerciseLibrary.dedupKey($0.name) == key
                }?.name
            }.value
            if let matchedName {
                var match = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == matchedName })
                match.fetchLimit = 1
                exercise = (try? context.fetch(match))?.first
            }
            loaded = true
        }
    }
}
