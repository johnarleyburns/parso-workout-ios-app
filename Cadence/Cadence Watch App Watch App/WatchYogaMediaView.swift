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

    private static func cacheKey(for media: YogaMedia) -> NSString {
        guard let data = media.data else {
            return "file|\(media.mediaID)|\(media.file)" as NSString
        }
        let head = Data(data.prefix(16)).base64EncodedString()
        let tail = Data(data.suffix(16)).base64EncodedString()
        return "data|\(media.mediaID)|\(data.count)|\(head)|\(tail)" as NSString
    }

    static func image(for media: YogaMedia?) -> UIImage? {
        guard let media else { return nil }
        let key = cacheKey(for: media)
        if let cached = cache.object(forKey: key) { return cached }
        let image: UIImage?
        if let data = media.data {
            image = UIImage(data: data)
        } else if let url = bundledURL(forMediaFile: media.file) {
            image = UIImage(contentsOfFile: url.path)
        } else {
            image = nil
        }
        guard let image else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
