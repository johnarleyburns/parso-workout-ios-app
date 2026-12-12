import SwiftUI
import UIKit
import CadenceCore
import CadencePhoneFeatures

/// Bundled fydb++ photo for one pose. Missing files show an explicit
/// no-media state instead of a blank card. The image is decoded once per file
/// so the one-second player countdown does not re-read it from disk.
struct YogaPhotoView: View {
    let media: YogaMedia?
    var height: CGFloat = 300

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: height)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .accessibilityLabel(Text(media?.attribution ?? ""))
            } else {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.quaternary)
                    .frame(height: height * 0.6)
                    .overlay {
                        VStack(spacing: 6) {
                            Image(systemName: "photo")
                                .font(.title2)
                            Text("No photo available")
                                .font(.footnote)
                        }
                        .foregroundStyle(.secondary)
                    }
            }
        }
        .task(id: media?.file) {
            image = nil
            guard let file = media?.file,
                  let url = YogaMediaAccess.url(forMediaFile: file) else { return }
            image = UIImage(contentsOfFile: url.path)
        }
    }
}
