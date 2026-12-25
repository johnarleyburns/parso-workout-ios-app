import ImageIO
import SwiftUI
import UIKit
import WatchKit
import CadenceCore
import CadenceWorkoutFeatures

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

/// The active pose photo: one height for every pose, width by the photo's
/// shape. A photo wider than the screen is trimmed at its sides, never shrunk.
struct WatchYogaPoseImage: View {
    let media: YogaMedia?

    var body: some View {
        let size = WatchYogaImageCache.image(for: media)?.size ?? .zero
        let width = WatchYogaPoseImageLayout.width(
            imageWidth: Double(size.width), imageHeight: Double(size.height),
            available: Double(WKInterfaceDevice.current().screenBounds.width) - 16)
        WatchYogaMediaView(media: media, contentMode: .fill, cornerRadius: 0)
            .frame(width: CGFloat(width), height: CGFloat(WatchYogaPoseImageLayout.height))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .frame(maxWidth: .infinity)
    }
}

@MainActor
enum WatchYogaImageCache {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 32
        return cache
    }()

    nonisolated private static func bundledURL(forMediaFile file: String) -> URL? {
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

    // MARK: List thumbnails

    private static let thumbnails: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 160
        return cache
    }()

    /// Longest side of a list photo: 64 pt wide at 2x, with room for tall poses.
    nonisolated private static let thumbnailPixels = 192

    static func cachedThumbnail(for media: YogaMedia?) -> UIImage? {
        media.flatMap { thumbnails.object(forKey: cacheKey(for: $0)) }
    }

    /// Decodes a small copy off the main actor.
    static func thumbnail(for media: YogaMedia?) async -> UIImage? {
        guard let media else { return nil }
        let key = cacheKey(for: media)
        if let cached = thumbnails.object(forKey: key) { return cached }
        let data = media.data
        let file = media.file
        let image = await Task.detached(priority: .userInitiated) {
            decodeThumbnail(data: data, file: file)
        }.value
        if let image { thumbnails.setObject(image, forKey: key) }
        return image
    }

    nonisolated private static func decodeThumbnail(data: Data?, file: String) -> UIImage? {
        let source: CGImageSource?
        if let data {
            source = CGImageSourceCreateWithData(data as CFData, nil)
        } else if let url = bundledURL(forMediaFile: file) {
            source = CGImageSourceCreateWithURL(url as CFURL, nil)
        } else {
            source = nil
        }
        guard let source else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: thumbnailPixels,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
    }
}
