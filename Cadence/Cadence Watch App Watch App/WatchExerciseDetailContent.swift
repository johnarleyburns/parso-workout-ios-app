import SwiftUI
import ImageIO
import CadenceCore

/// Photos, position cues, full instructions, muscles, equipment and sources.
/// Shared by exercise confirmation, Set Card info and routine previews.
struct WatchExerciseDetailContent: View {
    let exercise: Exercise
    @State private var enlarged: EnlargedExerciseImage?

    var body: some View {
        let imageURLs = WatchExerciseImageLoader.urls(named: exercise.imageName)
        let steps = exercise.localizedInstructions
        VStack(alignment: .leading, spacing: 8) {
            if !imageURLs.isEmpty {
                ForEach(Array(imageURLs.prefix(2).enumerated()), id: \.offset) { index, url in
                    exercisePhoto(url, index: index, total: min(2, imageURLs.count), steps: steps)
                }
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(WatchTone.surface)
                    .frame(height: 96)
                    .overlay {
                        Image(systemName: "photo")
                            .foregroundStyle(WatchTone.secondary)
                    }
            }

            if !steps.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: String(format: "%02d", index + 1) + " " + Self.stepLabel(index: index, total: steps.count, exerciseName: exercise.name))
                                .font(WatchType.bodySemibold)
                                .foregroundStyle(WatchTone.accent)
                            Text(step)
                                .font(WatchType.body)
                                .foregroundStyle(WatchTone.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                Text(exercise.displayFacetTags.prefix(3).joined(separator: " "))
                    .font(WatchType.caption)
                    .foregroundStyle(.secondary)
            }

            musclesAndSources
        }
        .watchEnlargedExerciseImage($enlarged)
    }

    private var musclesAndSources: some View {
        VStack(alignment: .leading, spacing: 4) {
            let primary = MuscleGroup.canonicalize(
                exercise.primaryMuscles.isEmpty ? exercise.muscleGroups : exercise.primaryMuscles)
            let supporting = MuscleGroup.canonicalize(
                exercise.secondaryMuscles.isEmpty
                    ? exercise.indirectMuscles.map(\.rawValue) : exercise.secondaryMuscles)
            if !primary.isEmpty {
                Text("Muscles")
                    .font(WatchType.captionBold)
                    .foregroundStyle(WatchTone.secondary)
                Text(primary.map(\.displayName).joined(separator: " · "))
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(WatchTone.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !supporting.isEmpty {
                Text(supporting.map(\.displayName).joined(separator: " · "))
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(WatchTone.cardio)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let equipment = exercise.equipmentValue?.displayName, !equipment.isEmpty {
                Text("Equipment")
                    .font(WatchType.captionBold)
                    .foregroundStyle(WatchTone.secondary)
                    .padding(.top, 2)
                Text(equipment)
                    .font(WatchType.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Exercise data: free-exercise-db (source data and imagery) · free-exercise-db++ (annotations)")
                .font(WatchType.caption)
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func exercisePhoto(_ url: URL, index: Int, total: Int,
                               steps: [String]) -> some View {
        if let image = CGImageSourceCreateWithURL(url as CFURL, nil)
            .flatMap({ CGImageSourceCreateImageAtIndex($0, 0, nil) }) {
            VStack(spacing: 3) {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 118)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onTapGesture {
                        WatchHaptics.tap()
                        enlarged = EnlargedExerciseImage(id: index, image: image)
                    }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel(Text("Enlarge photo"))
                Text("\(index + 1)/\(total)  \(Self.stepLabel(index: index, total: max(total, steps.count), exerciseName: exercise.name))")
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(WatchTone.accent)
                    .frame(maxWidth: .infinity)
                if index < steps.count {
                    Text(Self.cue(from: steps[index]))
                        .font(WatchType.bodySemibold)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            }
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(.secondary.opacity(0.18))
                .frame(height: 96)
                .overlay {
                    Image(systemName: "photo")
                        .foregroundStyle(.secondary)
                }
        }
    }

    static func stepLabel(index: Int, total: Int, exerciseName: String) -> String {
        let lower = exerciseName.lowercased()
        if lower.contains("deadlift") {
            if index == 0 { return "Set up" }
            if index >= max(1, total - 1) { return "Stand" }
            return "Pull"
        }
        if lower.contains("bench") {
            if index == 0 { return "Start" }
            if index == 1 { return "Lower" }
            if index >= max(1, total - 1) { return "Return" }
            return "Press"
        }
        if index == 0 { return "Start" }
        if index >= max(1, total - 1) { return "Finish" }
        return "Step \(index + 1)"
    }

    static func cue(from instruction: String) -> String {
        let trimmed = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let end = trimmed.firstIndex(where: { $0 == "." || $0 == "!" || $0 == "?" }) else {
            return trimmed.count > 64 ? String(trimmed.prefix(61)) + "…" : trimmed
        }
        let sentence = String(trimmed[...end])
        return sentence.count > 64 ? String(sentence.prefix(61)) + "…" : sentence
    }
}

struct EnlargedExerciseImage: Identifiable {
    let id: Int
    let image: CGImage
}

extension View {
    /// Presents the tapped exercise photo full-screen so it can be inspected.
    func watchEnlargedExerciseImage(_ item: Binding<EnlargedExerciseImage?>) -> some View {
        fullScreenCover(item: item) { enlarged in
            ZStack {
                Color.black.ignoresSafeArea()
                Image(decorative: enlarged.image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFit()
                    .padding(8)
            }
            .onTapGesture { item.wrappedValue = nil }
            .accessibilityIdentifier("watchExercise.photoEnlarged")
        }
    }
}
