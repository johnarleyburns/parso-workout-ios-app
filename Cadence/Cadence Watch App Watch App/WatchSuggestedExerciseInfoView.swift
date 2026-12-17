import SwiftUI
import SwiftData
import CadenceCore

/// Technique view for an exercise: photo and first cue first, then the full
/// guide with both photos, every step, muscles, equipment and sources.
struct WatchSuggestedExerciseInfoView: View {
    let name: String
    @Environment(\.modelContext) private var context
    @State private var exercise: Exercise?
    @State private var loaded = false
    @State private var showingFullGuide = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let exercise {
                    if showingFullGuide {
                        WatchExerciseDetailContent(exercise: exercise)
                    } else {
                        techniquePreview(exercise)
                    }
                    attribution
                } else if loaded {
                    Text("Exercise details unavailable. Sync your library and try again.")
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ProgressView("Loading details…")
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(exercise?.name.localizedExerciseName ?? name)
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

    @ViewBuilder
    private func techniquePreview(_ exercise: Exercise) -> some View {
        if let image = WatchExerciseImageLoader.image(named: exercise.imageName, position: 0) {
            Image(decorative: image, scale: 1, orientation: .up)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(maxHeight: 120)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(WatchTone.surface)
                .frame(height: 96)
                .overlay {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .foregroundStyle(WatchTone.secondary)
                }
        }
        let steps = exercise.localizedInstructions
        VStack(spacing: 3) {
            Text("1 \(WatchExerciseDetailContent.stepLabel(index: 0, total: max(1, steps.count), exerciseName: exercise.name))")
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.accent)
            if let first = steps.first {
                Text(WatchExerciseDetailContent.cue(from: first))
                    .font(WatchType.bodySemibold)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        Button {
            WatchHaptics.tap()
            withAnimation(.easeOut(duration: 0.18)) { showingFullGuide = true }
        } label: {
            HStack(spacing: 3) {
                Text("See the lift")
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
            }
            .font(WatchType.bodySemibold)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("watchSuggestedExercise.seeTheLift")
    }

    private var attribution: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Exercise data:")
                .foregroundStyle(WatchTone.secondary)
            Link("free-exercise-db (source data and imagery)", destination: ExerciseLibrary.exerciseRepoURL)
                .foregroundStyle(WatchTone.accent)
            Link("free-exercise-db++ (annotations)", destination: ExerciseLibrary.exerciseAnnotationRepoURL)
                .foregroundStyle(WatchTone.accent)
        }
        .font(WatchType.caption)
        .fixedSize(horizontal: false, vertical: true)
    }
}
