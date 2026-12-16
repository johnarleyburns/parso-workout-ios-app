import SwiftUI
import UIKit
import CadenceCore
import CadencePhoneFeatures

/// Bundled fydb++ photo for one pose. Missing files show an explicit
/// no-media state instead of a blank card. The image is decoded once per file
/// so the one-second player countdown does not re-read it from disk.
struct YogaPhotoView: View {
    let media: YogaMedia?
    var height: CGFloat = CGFloat(LayoutMetrics.artworkHeroHeight)

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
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
        .task(id: media?.mediaID) {
            image = nil
            if let data = media?.data, let decoded = UIImage(data: data) {
                image = decoded
                return
            }
            guard let file = media?.file,
                  let url = YogaMediaAccess.url(forMediaFile: file) else { return }
            image = UIImage(contentsOfFile: url.path)
        }
    }
}
