import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Bundled fydb++ photo for one pose. Missing files show an explicit
/// no-media state instead of a blank card. Decoding, downsampling, and caching
/// run through `YogaImagePipeline` off the main actor, so scrolling pose and
/// routine lists never reads or rasterizes photos inside a body evaluation.
struct YogaPhotoView: View {
    let media: YogaMedia?
    var height: CGFloat = CGFloat(LayoutMetrics.artworkHeroHeight)

    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?
    @State private var loadedKey: String?

    private var request: YogaImageRequest? {
        guard let media else { return nil }
        let pixels = Int((max(1, height) * max(1, displayScale)).rounded(.up))
        return YogaImageRequest(media: media,
                                maxPixel: min(2048, max(96, pixels)))
    }

    var body: some View {
        Group {
            if let image, let request, loadedKey == request.cacheKey {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: height)
                    .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
                    .accessibilityLabel(Text(media?.attribution ?? ""))
            } else {
                RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
                    .fill(CadenceTheme.raisedSurface)
                    .frame(height: height * 0.6)
                    .overlay {
                        VStack(spacing: 6) {
                            Image(systemName: "photo")
                                .cadenceFont(.title)
                            Text("No photo available")
                                .cadenceFont(.caption)
                        }
                        .foregroundStyle(CadenceTheme.textSecondary)
                    }
            }
        }
        .task(id: request?.cacheKey) {
            guard let request else {
                image = nil
                loadedKey = nil
                return
            }
            let key = request.cacheKey
            if loadedKey != key {
                image = nil
            }
            let decoded = await YogaImagePipeline.shared.image(for: request)
            guard !Task.isCancelled else { return }
            image = decoded
            loadedKey = key
        }
    }
}
