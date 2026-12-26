import Foundation
import UIKit
import ImageIO
import SwiftData
import CadenceCore
import CadenceExerciseImages
import CadencePhoneFeatures

/// One ordered frame request for an exercise photograph, either bundled or a
/// user-supplied custom photo stored on the Exercise row.
struct ExerciseImageSlotRequest: Hashable, Sendable {
    let slotID: String
    let exerciseID: UUID?
    let imageName: String?
    let customPhotoCount: Int
    let assetRevision: String
    let position: Int
    let pointWidth: Double
    let pointHeight: Double
    let scale: Double

    var cacheKey: String {
        ExerciseImageCacheKey.make(
            slotID: slotID,
            exerciseID: exerciseID,
            imageName: imageName,
            assetRevision: assetRevision,
            position: position,
            pointWidth: pointWidth,
            pointHeight: pointHeight,
            scale: scale,
            customPhotoCount: customPhotoCount)
    }

    var expectsBundledOrCustomMedia: Bool {
        customPhotoCount > position || !(imageName ?? "").isEmpty
    }

    static func thumbnail(slotID: String,
                          exerciseID: UUID?,
                          imageName: String?,
                          customPhotoCount: Int,
                          compact: Bool,
                          scale: Double,
                          assetRevision: String = "asset-v1",
                          dimension: Double? = nil) -> ExerciseImageSlotRequest {
        let layout = ExerciseThumbnailLayout.resolve(compact: compact)
        let side = dimension ?? 0
        return ExerciseImageSlotRequest(
            slotID: slotID,
            exerciseID: exerciseID,
            imageName: imageName,
            customPhotoCount: customPhotoCount,
            assetRevision: assetRevision,
            position: 0,
            pointWidth: dimension == nil ? layout.width : side,
            pointHeight: dimension == nil ? layout.height : side,
            scale: max(1, scale))
    }

    static func photo(slotID: String,
                      exerciseID: UUID?,
                      imageName: String?,
                      customPhotoCount: Int,
                      position: Int,
                      pointWidth: Double,
                      pointHeight: Double,
                      scale: Double,
                      assetRevision: String = "asset-v1") -> ExerciseImageSlotRequest {
        ExerciseImageSlotRequest(
            slotID: slotID,
            exerciseID: exerciseID,
            imageName: imageName,
            customPhotoCount: customPhotoCount,
            assetRevision: assetRevision,
            position: position,
            pointWidth: max(1, pointWidth),
            pointHeight: max(1, pointHeight),
            scale: max(1, scale))
    }
}

/// Downsampled bitmap produced entirely off the main actor. It carries only
/// value bytes so decoding never crosses an actor boundary as a non-Sendable
/// image object; the main actor wraps these bytes in a CGImage without any
/// file read or image decode.
private struct ExerciseDecodedBitmap: Sendable {
    let width: Int
    let height: Int
    let bytesPerRow: Int
    let bytes: Data

    func makeCGImage() -> CGImage? {
        guard width > 0, height > 0, bytesPerRow > 0,
              let provider = CGDataProvider(data: bytes as CFData) else { return nil }
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
            .union(.byteOrder32Big)
        return CGImage(width: width,
                       height: height,
                       bitsPerComponent: 8,
                       bitsPerPixel: 32,
                       bytesPerRow: bytesPerRow,
                       space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: info,
                       provider: provider,
                       decode: nil,
                       shouldInterpolate: true,
                       intent: .defaultIntent)
    }
}

/// Shared asynchronous exercise photography pipeline. Bundled frames are read
/// and downsampled with ImageIO off the main actor; custom photos are fetched
/// from an isolated SwiftData context by stable exercise ID and never cross
/// the actor boundary as managed models. Results are cached by asset revision,
/// frame position, target pixel size and display scale, duplicate requests are
/// coalesced, abandoned requests never cancel a shared decode, and the bounded
/// cache is purged on memory warnings.
@MainActor
final class ExerciseImagePipeline {
    static let shared = ExerciseImagePipeline()

    private final class CachedImage {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let cache: NSCache<NSString, CachedImage> = {
        let cache = NSCache<NSString, CachedImage>()
        cache.countLimit = 180
        cache.totalCostLimit = 28 * 1024 * 1024
        return cache
    }()
    private var inFlight: [String: Task<ExerciseDecodedBitmap?, Never>] = [:]

    private init() {
        _ = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.purge() }
        }
    }

    func cachedImage(for request: ExerciseImageSlotRequest) -> CGImage? {
        cache.object(forKey: request.cacheKey as NSString)?.image
    }

    func image(for request: ExerciseImageSlotRequest,
               container: ModelContainer?) async -> CGImage? {
        guard request.expectsBundledOrCustomMedia else { return nil }
        let key = request.cacheKey
        if let cached = cache.object(forKey: key as NSString)?.image {
            return cached
        }
        if let existing = inFlight[key] {
            let bitmap = await existing.value
            guard !Task.isCancelled, let bitmap else { return nil }
            return publish(bitmap, for: key)
        }
        let task = Task.detached(priority: .userInitiated) { () -> ExerciseDecodedBitmap? in
            await ExerciseImageDecoder.shared.decode(request: request, container: container)
        }
        inFlight[key] = task
        let bitmap = await task.value
        inFlight[key] = nil
        guard !Task.isCancelled, let bitmap else { return nil }
        return publish(bitmap, for: key)
    }

    private func publish(_ bitmap: ExerciseDecodedBitmap, for key: String) -> CGImage? {
        if let cached = cache.object(forKey: key as NSString)?.image { return cached }
        guard let image = bitmap.makeCGImage() else { return nil }
        cache.setObject(CachedImage(image), forKey: key as NSString,
                        cost: max(1, bitmap.bytes.count))
        return image
    }

    /// Preload only a small explicit set (the current and next lift) so
    /// scrolling a long plan never decodes the whole catalog. Utility priority
    /// keeps visible row requests ahead of speculative work.
    func preload(_ requests: [ExerciseImageSlotRequest], container: ModelContainer?) {
        var seen = Set<String>()
        for request in requests where seen.insert(request.cacheKey).inserted {
            if seen.count > 4 { break }
            if cachedImage(for: request) != nil { continue }
            Task(priority: .utility) { [weak self] in
                _ = await self?.image(for: request, container: container)
            }
        }
    }

    func purge() {
        cache.removeAllObjects()
        for task in inFlight.values { task.cancel() }
        inFlight.removeAll()
    }

    func invalidate(exerciseID: UUID) {
        // Custom photo edits invalidate any cached frame that names the moved
        // exercise. The next load uses the new bytes under a new revision key.
        purge()
    }
}

/// Bounded concurrency for ImageIO decodes. The old single serial actor turned
/// a screen with a dozen thumbnails into a multi-second queue; unbounded
/// concurrent HEIC decodes stalled the simulator, so keep a small pool.
private actor ExerciseImageDecodeLimiter {
    private let limit: Int
    private var active = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) { self.limit = max(1, limit) }

    func acquire() async {
        if active < limit {
            active += 1
            return
        }
        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func release() {
        if waiters.isEmpty {
            active = max(0, active - 1)
        } else {
            let next = waiters.removeFirst()
            next.resume()
        }
    }
}

/// Decode/downsample coordinator. Every decode runs off the main actor with a
/// bounded concurrency pool instead of one global serial queue.
private actor ExerciseImageDecoder {
    static let shared = ExerciseImageDecoder()
    #if targetEnvironment(simulator)
    // The simulator's software HEIC decoder can hang when several photos decode at once.
    private static let limiter = ExerciseImageDecodeLimiter(limit: 1)
    #else
    private static let limiter = ExerciseImageDecodeLimiter(limit: 3)
    #endif

    nonisolated func decode(request: ExerciseImageSlotRequest,
                            container: ModelContainer?) async -> ExerciseDecodedBitmap? {
        guard !Task.isCancelled else { return nil }
        await Self.limiter.acquire()
        guard !Task.isCancelled else {
            await Self.limiter.release()
            return nil
        }
        let result = Self.decodeSync(request: request, container: container)
        await Self.limiter.release()
        return result
    }

    private nonisolated static func decodeSync(request: ExerciseImageSlotRequest,
                                              container: ModelContainer?) -> ExerciseDecodedBitmap? {
        let source: CGImageSource?
        if request.customPhotoCount > request.position,
           let exerciseID = request.exerciseID,
           let container {
            let data = customPhotoData(exerciseID: exerciseID,
                                       position: request.position,
                                       container: container)
            if let data {
                source = CGImageSourceCreateWithData(
                    data as CFData,
                    [kCGImageSourceShouldCache: false] as CFDictionary)
            } else {
                source = nil
            }
        } else if let url = ExerciseLibrary.imageURLs(forImageName: request.imageName)
            .dropFirst(max(0, request.position)).first {
            source = CGImageSourceCreateWithURL(
                url as CFURL,
                [kCGImageSourceShouldCache: false] as CFDictionary)
        } else {
            source = nil
        }
        guard let source else { return nil }
        let maxPixel = Int(max(1, max(request.pointWidth, request.pointHeight)
            * max(1, request.scale)).rounded(.up))
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return downsample(decoded)
    }

    private nonisolated static func downsample(_ image: CGImage) -> ExerciseDecodedBitmap? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }
        let bytesPerRow = width * 4
        var bytes = Data(count: bytesPerRow * height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
            .union(.byteOrder32Big)
        let drew = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let context = CGContext(data: base,
                                          width: width,
                                          height: height,
                                          bitsPerComponent: 8,
                                          bytesPerRow: bytesPerRow,
                                          space: colorSpace,
                                          bitmapInfo: bitmapInfo.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drew else { return nil }
        return ExerciseDecodedBitmap(width: width, height: height,
                                     bytesPerRow: bytesPerRow, bytes: bytes)
    }

    private nonisolated static func customPhotoData(exerciseID: UUID,
                                                    position: Int,
                                                    container: ModelContainer) -> Data? {
        let context = ModelContext(container)
        var descriptor = FetchDescriptor<Exercise>(
            predicate: #Predicate { $0.id == exerciseID })
        descriptor.fetchLimit = 1
        guard let exercise = try? context.fetch(descriptor).first else { return nil }
        return position == 0 ? exercise.customPhotoData1 : exercise.customPhotoData2
    }
}
