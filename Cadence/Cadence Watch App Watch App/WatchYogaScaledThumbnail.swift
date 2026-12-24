import SwiftUI
import CadenceCore

/// Watch Yoga list thumbnail: constant image width for the allowed row space,
/// with height fitted to the photo's aspect ratio so the row is only as tall
/// as the image plus its margin. The photo is decoded at list size off the main
/// actor, so scrolling never waits for a full-size JPEG.
struct WatchYogaScaledThumbnail: View {
    static let rowWidth: CGFloat = 64

    let media: YogaMedia?
    var width: CGFloat = WatchYogaScaledThumbnail.rowWidth
    var cornerRadius: CGFloat = 8

    @State private var loaded: UIImage?

    var body: some View {
        let image = loaded ?? WatchYogaImageCache.cachedThumbnail(for: media)
        let height = image.map { image in
            width * image.size.height / max(CGFloat(1), image.size.width)
        } ?? width * 0.75
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: width, height: height)
            } else {
                ZStack {
                    Rectangle().fill(WatchTone.surfaceRaised)
                    Image(systemName: "figure.yoga")
                        .watchTitle()
                        .foregroundStyle(WatchTone.yoga)
                }
                .frame(width: width, height: height)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
        .task(id: media?.mediaID) {
            loaded = await WatchYogaImageCache.thumbnail(for: media)
        }
    }
}
