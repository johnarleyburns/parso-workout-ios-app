import SwiftUI
import ImageIO
import CadenceCore

/// Photos, first steps, and facets for the Add Exercise preview's "Show
/// Detail" page. Split out of `WatchAddExerciseView` to keep that file within
/// the 400-line budget; the content is unchanged.
struct WatchExerciseDetailContent: View {
    let exercise: Exercise

    /// The marketing how-to capture needs the steps visible beside the
    /// demonstration photos; the normal watch screen keeps them full-size.
    private var compactImageHeight: CGFloat? {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-CadenceWatchScreenshotHowTo") ? 78 : nil
        #else
        nil
        #endif
    }

    var body: some View {
        let imageURLs = WatchExerciseImageCatalog.imageURLs(forImageName: exercise.imageName)
        if !imageURLs.isEmpty {
            ForEach(imageURLs, id: \.self) { url in
                exerciseImage(url)
            }
        }

        if !exercise.localizedInstructions.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(exercise.localizedInstructions.prefix(4).enumerated()), id: \.offset) { index, step in
                    Text("\(index + 1). \(step)")
                        .font(WatchType.caption)
                }
            }
        } else {
            Text(exercise.displayFacetTags.prefix(3).joined(separator: " "))
                .font(WatchType.caption)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func exerciseImage(_ url: URL) -> some View {
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
            Image(decorative: image, scale: 1, orientation: .up)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(maxHeight: compactImageHeight)
                .clipShape(RoundedRectangle(cornerRadius: 8))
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
}

private enum WatchExerciseImageCatalog {
    private static let positions = [0, 1]

    static func imageURLs(forImageName name: String?) -> [URL] {
        guard let name, !name.isEmpty else { return [] }
        return positions.compactMap { position in
            // Xcode's synchronized Watch resource group flattens files into
            // the app bundle. Keep the exercise name in each filename so the
            // two images per exercise remain addressable without collisions.
            Bundle.main.url(forResource: "\(name)_\(position)",
                            withExtension: "heic",
                            subdirectory: nil)
        }
    }
}
