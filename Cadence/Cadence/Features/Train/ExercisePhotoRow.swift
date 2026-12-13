import SwiftUI
import CadenceCore
import CadenceExerciseImages
import CadencePhoneFeatures

/// Start and end positions for the exercise, side by side. The live workout
/// card shows this only while expanded; the same photography and its
/// attribution stay available in the exercise's Info sheet.
struct ExercisePhotoRow: View {
    let imageName: String?

    private var urls: [URL] {
        ExerciseLibrary.imageURLs(forImageName: imageName)
    }

    var body: some View {
        if !urls.isEmpty {
            HStack(spacing: CGFloat(LayoutMetrics.compactSpacing)) {
                ForEach(urls, id: \.self) { url in
                    photo(url)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Exercise demonstration"))
        }
    }

    private func photo(_ url: URL) -> some View {
        // The clear layout cell owns the row width; the image is an overlay so
        // its intrinsic aspect ratio can never widen the enclosing list/card.
        // Without this, expanding a photo can blow out the row width and make
        // the whole screen look zoomed/cropped.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: CGFloat(LayoutMetrics.artworkInlineHeight))
            .overlay {
                if let image = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color(.secondarySystemBackground)
                        .overlay {
                            Image(systemName: "photo.slash")
                                .font(CadenceType.caption)
                                .foregroundStyle(.secondary)
                        }
                }
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.artworkCompactCornerRadius),
                                     style: .continuous))
    }
}
