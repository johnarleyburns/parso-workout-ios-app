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
        Group {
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
        .frame(maxWidth: .infinity)
        .frame(height: CGFloat(LayoutMetrics.artworkInlineHeight))
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.artworkCompactCornerRadius),
                                     style: .continuous))
    }
}
