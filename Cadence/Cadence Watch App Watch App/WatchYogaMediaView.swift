import SwiftUI
import UIKit
import CadenceCore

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

    private static func bundledURL(forMediaFile file: String) -> URL? {
        guard !file.isEmpty else { return nil }
        var name = file
        if name.hasPrefix("thumbs/") { name.removeFirst("thumbs/".count) }
        if name.hasSuffix(".jpg") { name.removeLast(".jpg".count) }
        return Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "YogaImages")
            ?? Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "YogaMedia/thumbs")
            ?? Bundle.main.url(forResource: name, withExtension: "jpg")
    }

    static func image(for media: YogaMedia?) -> UIImage? {
        guard let media else { return nil }
        if let data = media.data, let image = UIImage(data: data) { return image }
        let key = media.file as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let url = bundledURL(forMediaFile: media.file),
              let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
