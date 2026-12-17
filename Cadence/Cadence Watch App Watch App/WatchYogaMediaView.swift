import SwiftUI
import UIKit
import CadenceCore
import CadenceYogaMedia

/// Renders a bundled or custom yoga photo on the Watch. Images are cached
/// because multiple rows and the player can ask for the same pose photo.
struct WatchYogaMediaView: View {
    let media: YogaMedia?
    var contentMode: ContentMode = .fill
    var cornerRadius: CGFloat = 10

    var body: some View {
        Group {
            if let image = WatchYogaImageCache.image(for: media) {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                ZStack {
                    Rectangle().fill(WatchTone.surfaceRaised)
                    Image(systemName: "figure.yoga")
                        .watchTitle()
                        .foregroundStyle(WatchTone.yoga)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .accessibilityHidden(true)
    }
}

@MainActor
enum WatchYogaImageCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 32
        return cache
    }()

    static func image(for media: YogaMedia?) -> UIImage? {
        guard let media else { return nil }
        if let data = media.data, let image = UIImage(data: data) { return image }
        let key = media.file as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let url = YogaMediaStore.url(forMediaFile: media.file),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
