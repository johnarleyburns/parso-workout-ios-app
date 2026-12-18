import UIKit

/// Downscales owner-selected photos before they are persisted. Keeping the
/// stored JPEG bounded makes two exercise photos and a pose photo safe to carry
/// inside the local SwiftData store and its lossless JSON backup.
enum CustomPhotoCompressor {
    static let maximumDimension: CGFloat = 1600
    static let jpegQuality: CGFloat = 0.82

    static func compress(_ data: Data,
                         maximumDimension: CGFloat = maximumDimension,
                         quality: CGFloat = jpegQuality) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }
        let longest = max(pixelWidth, pixelHeight)
        let ratio = min(1, max(1, maximumDimension) / longest)
        let size = CGSize(width: max(1, pixelWidth * ratio),
                          height: max(1, pixelHeight * ratio))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: min(max(quality, 0.1), 1))
    }
}
