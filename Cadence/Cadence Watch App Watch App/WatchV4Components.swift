import SwiftUI
import ImageIO
import CadenceCore
import CadenceWorkoutFeatures

/// Cladiron Watch v4 two-line card row: a bold title with a secondary line
/// beneath it, used by previews, routines and workout reviews.
struct WatchTitleSubtitleCard: View {
    let title: String
    var subtitle: String = ""
    var icon: String? = nil
    var iconColor: Color = WatchTone.accent
    var fill: Color = WatchTone.surface
    var trailingText: String? = nil
    var trailingColor: Color = WatchTone.secondary
    var showsChevron = false
    var showsCheck = false
    var titleColor: Color = WatchTone.primary
    var subtitleColor: Color = WatchTone.secondary

    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(iconColor)
                    .frame(width: 24)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(titleColor)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(WatchType.caption)
                        .foregroundStyle(subtitleColor)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailingText {
                Text(trailingText)
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(trailingColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if showsCheck {
                Image(systemName: "checkmark")
                    .font(WatchType.captionBold)
                    .foregroundStyle(WatchTone.accent)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(fill))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Square exercise photo used in Find results, exercise lists and workout
/// previews. Falls back to a quiet glyph when an exercise has no image.
struct WatchExerciseThumbnail: View {
    let imageName: String?
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let image = WatchExerciseImageLoader.image(named: imageName, position: 0) {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(WatchTone.surfaceRaised)
                    .overlay {
                        Image(systemName: "dumbbell.fill")
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }
}

enum WatchExerciseImageLoader {
    static func image(named name: String?, position: Int) -> CGImage? {
        guard let name, !name.isEmpty,
              let url = Bundle.main.url(forResource: "\(name)_\(position)",
                                        withExtension: "heic",
                                        subdirectory: nil),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    static func urls(named name: String?) -> [URL] {
        guard let name, !name.isEmpty else { return [] }
        return [0, 1].compactMap { position in
            Bundle.main.url(forResource: "\(name)_\(position)",
                            withExtension: "heic",
                            subdirectory: nil)
        }
    }
}

/// Primary muscle line for an exercise catalog row (for example "Chest").
enum WatchExerciseMuscleText {
    static func primary(for entry: ExerciseCatalogEntry) -> String {
        entry.summaryMuscleGroups.first?.displayName ?? ""
    }

    static func primary(for exercise: Exercise) -> String {
        let groups = exercise.primaryMuscles.isEmpty ? exercise.muscleGroups : exercise.primaryMuscles
        return MuscleGroup.canonicalize(groups).first?.displayName ?? ""
    }

    static func supporting(for exercise: Exercise) -> [String] {
        let groups = exercise.secondaryMuscles.isEmpty
            ? exercise.indirectMuscles.map(\.rawValue)
            : exercise.secondaryMuscles
        return MuscleGroup.canonicalize(groups).map(\.displayName)
    }
}
