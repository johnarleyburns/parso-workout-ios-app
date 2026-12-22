import Foundation
import UIKit
import CadenceCore
import CadencePhoneFeatures

/// Request for one bundled or owner-supplied Yoga photograph. The key includes
/// the media identity, file name, data signature, and target pixel size so a
/// thumbnail and hero photo never evict each other and an edited custom photo
/// does not reuse stale pixels.
struct YogaImageRequest: Hashable, Sendable {
    let media: YogaMedia
    let maxPixel: Int

    var cacheKey: String {
        let dataSignature = media.data.map {
            "\($0.count)-\(Data($0.prefix(8)).base64EncodedString())"
        } ?? "-"
        return "\(media.mediaID)|\(media.file)|\(dataSignature)|\(maxPixel)"
    }
}

/// Shared asynchronous Yoga photo pipeline. Bundled files and owner-supplied
/// JPEG data are read and downsampled with ImageIO off the main actor; results
/// held in a bounded `NSCache`; duplicate row requests are coalesced; cancelled
/// rows cancel their work; and memory warnings purge the cache.
@MainActor
final class YogaImagePipeline {
    static let shared = YogaImagePipeline()

    private final class CachedImage {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let cache: NSCache<NSString, CachedImage> = {
        let cache = NSCache<NSString, CachedImage>()
        cache.countLimit = 160
        cache.totalCostLimit = 24 * 1024 * 1024
        return cache
    }()
    private var inFlight: [String: Task<DecodedImageBitmap?, Never>] = [:]

    private init() {
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.purge() }
        }
    }

    func cachedImage(for request: YogaImageRequest) -> CGImage? {
        cache.object(forKey: request.cacheKey as NSString)?.image
    }

    func image(for request: YogaImageRequest) async -> CGImage? {
        let key = request.cacheKey
        if let cached = cache.object(forKey: key as NSString)?.image {
            return cached
        }
        if let existing = inFlight[key] {
            let bitmap = await withTaskCancellationHandler(operation: {
                await existing.value
            }, onCancel: {
                existing.cancel()
            })
            guard !Task.isCancelled, let bitmap else { return nil }
            let image = bitmap.makeCGImage()
            if let image {
                cache.setObject(CachedImage(image), forKey: key as NSString,
                                cost: max(1, bitmap.bytes.count))
            }
            return image
        }
        let task = Task.detached(priority: .userInitiated) {
            await YogaImageDecoder.shared.decode(request: request)
        }
        inFlight[key] = task
        let bitmap = await withTaskCancellationHandler(operation: {
            await task.value
        }, onCancel: {
            task.cancel()
        })
        inFlight[key] = nil
        guard !Task.isCancelled, let bitmap else { return nil }
        let image = bitmap.makeCGImage()
        if let image {
            cache.setObject(CachedImage(image), forKey: key as NSString,
                            cost: max(1, bitmap.bytes.count))
        }
        return image
    }

    func purge() {
        cache.removeAllObjects()
        for task in inFlight.values { task.cancel() }
        inFlight.removeAll()
    }
}

private actor YogaImageDecoder {
    static let shared = YogaImageDecoder()

    func decode(request: YogaImageRequest) -> DecodedImageBitmap? {
        guard !Task.isCancelled else { return nil }
        if let data = request.media.data {
            return ImageBitmapDecoder.decode(data: data, maxPixelSize: request.maxPixel)
        }
        guard let url = YogaMediaAccess.url(forMediaFile: request.media.file) else {
            return nil
        }
        return ImageBitmapDecoder.decode(url: url, maxPixelSize: request.maxPixel)
    }
}
