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
                    .watchBodySemibold()
                    .foregroundStyle(iconColor)
                    .frame(width: 24)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .watchBodySemibold()
                    .foregroundStyle(titleColor)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .watchCaption()
                        .foregroundStyle(subtitleColor)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailingText {
                Text(trailingText)
                    .watchCaptionSemibold()
                    .foregroundStyle(trailingColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if showsCheck {
                Image(systemName: "checkmark")
                    .watchCaptionBold()
                    .foregroundStyle(WatchTone.accent)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .watchCaptionSemibold()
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
/// previews. Decodes a downsampled, cached thumbnail off the main actor so a
/// routine preview with many rows does not freeze while images decode.
struct WatchExerciseThumbnail: View {
    let imageName: String?
    var size: CGFloat = 40
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFill()
            } else {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(WatchTone.surfaceRaised)
                    .overlay {
                        Image(systemName: "dumbbell.fill")
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .task(id: "\(imageName ?? "")-\(Int(size))") {
            guard let imageName, !imageName.isEmpty else {
                image = nil
                return
            }
            if let cached = WatchExerciseImageLoader.cachedThumbnail(named: imageName,
                                                                     maxPixelSize: size) {
                image = cached
                return
            }
            let loaded = await WatchExerciseImageLoader.thumbnail(named: imageName, maxPixelSize: size)
            guard !Task.isCancelled else { return }
            image = loaded
        }
        .accessibilityHidden(true)
    }
}

/// Lightweight exercise info for the Strength preview rows and muscle summary.
/// Kept as values so the review screen never carries live SwiftData models.
struct WatchPreviewExerciseDetail: Equatable, Sendable {
    let imageName: String?
    let primaryMuscleText: String
    let directMuscles: [MuscleGroup]
    let indirectMuscles: [MuscleGroup]

    init(exercise: Exercise) {
        imageName = exercise.imageName
        primaryMuscleText = WatchExerciseMuscleText.primary(for: exercise)
        directMuscles = exercise.directMuscles.isEmpty
            ? MuscleGroup.canonicalize(exercise.primaryMuscles.isEmpty
                ? exercise.muscleGroups : exercise.primaryMuscles)
            : exercise.directMuscles
        indirectMuscles = exercise.indirectMuscles.isEmpty
            ? MuscleGroup.canonicalize(exercise.secondaryMuscles)
            : exercise.indirectMuscles
    }
}

private final class WatchCachedThumbnail: NSObject {
    let image: CGImage
    init(_ image: CGImage) {
        self.image = image
    }
}

private struct WatchDecodedExerciseImage: @unchecked Sendable {
    let image: CGImage
}

@MainActor
enum WatchExerciseImageLoader {
    private static let thumbnailCache: NSCache<NSString, WatchCachedThumbnail> = {
        let cache = NSCache<NSString, WatchCachedThumbnail>()
        cache.countLimit = 160
        return cache
    }()

    private static func key(name: String, maxPixelSize: CGFloat) -> NSString {
        "\(name)#\(Int(maxPixelSize.rounded(.up)))" as NSString
    }

    static func cachedThumbnail(named name: String?, maxPixelSize: CGFloat) -> CGImage? {
        guard let name, !name.isEmpty else { return nil }
        return thumbnailCache.object(forKey: key(name: name, maxPixelSize: maxPixelSize))?.image
    }

    static func thumbnail(named name: String?, maxPixelSize: CGFloat) async -> CGImage? {
        guard let name, !name.isEmpty else { return nil }
        if let cached = cachedThumbnail(named: name, maxPixelSize: maxPixelSize) { return cached }
        let cacheKey = key(name: name, maxPixelSize: maxPixelSize)
        let pixelLimit = Int(max(1, maxPixelSize.rounded(.up)))
        guard let url = Bundle.main.url(forResource: "\(name)_0",
                                        withExtension: "heic",
                                        subdirectory: nil) else { return nil }
        let decoded = await Task.detached(priority: .userInitiated) { () -> WatchDecodedExerciseImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: pixelLimit,
                kCGImageSourceShouldCacheImmediately: true
            ]
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
                ?? CGImageSourceCreateImageAtIndex(source, 0, nil)
            return image.map { WatchDecodedExerciseImage(image: $0) }
        }.value
        guard let decoded else { return nil }
        thumbnailCache.setObject(WatchCachedThumbnail(decoded.image), forKey: cacheKey)
        return decoded.image
    }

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
