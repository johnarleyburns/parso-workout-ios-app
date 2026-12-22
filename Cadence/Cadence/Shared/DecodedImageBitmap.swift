import Foundation
import CoreGraphics
import ImageIO

/// Downsampled RGBA bitmap produced entirely off the main actor. It carries
/// only Sendable value bytes, so callers wrap it in a `CGImage` on the main
/// actor without any file read, image decode, or non-Sendable image crossing
/// an isolation boundary.
struct DecodedImageBitmap: Sendable {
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

/// Stateless ImageIO helper. Call from a detached task or actor so decoding
/// never runs on the main actor.
enum ImageBitmapDecoder {
    static func decode(data: Data, maxPixelSize: Int) -> DecodedImageBitmap? {
        guard let source = CGImageSourceCreateWithData(
            data as CFData,
            [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return decode(source: source, maxPixelSize: maxPixelSize)
    }

    static func decode(url: URL, maxPixelSize: Int) -> DecodedImageBitmap? {
        guard let source = CGImageSourceCreateWithURL(
            url as CFURL,
            [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        return decode(source: source, maxPixelSize: maxPixelSize)
    }

    private static func decode(source: CGImageSource, maxPixelSize: Int) -> DecodedImageBitmap? {
        guard !Task.isCancelled else { return nil }
        let maxPixel = max(1, maxPixelSize)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            ?? CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }

        let width = decoded.width
        let height = decoded.height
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
            context.draw(decoded, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drew else { return nil }
        return DecodedImageBitmap(width: width, height: height,
                                  bytesPerRow: bytesPerRow, bytes: bytes)
    }
}
