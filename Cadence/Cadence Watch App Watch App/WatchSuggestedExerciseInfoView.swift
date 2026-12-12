import SwiftUI
import SwiftData
import CadenceCore

struct WatchSuggestedExerciseInfoView: View {
    let name: String
    @Environment(\.modelContext) private var context
    @State private var exercise: Exercise?
    @State private var loaded = false

    var body: some View {
        ScrollView {
            if let exercise {
                WatchExerciseDetailContent(exercise: exercise)
            } else if loaded {
                Text("Exercise details unavailable. Sync your library and try again.")
                    .font(WatchType.body)
            } else {
                ProgressView("Loading details…")
            }
        }
        .navigationTitle(exercise?.name.localizedExerciseName ?? name)
        .task(id: name) {
            // One indexed row first; only a rare alias miss falls back to the
            // full catalog, and that scan runs on a background context.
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
