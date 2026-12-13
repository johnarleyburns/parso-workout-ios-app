import SwiftUI
import SwiftData
import CadenceCore
import CadenceExerciseImages
import CadencePhoneFeatures

/// Start and end positions for the exercise, side by side. The live workout
/// card shows this only while expanded; the same photography and its
/// attribution stay available in the exercise's Info sheet.
struct ExercisePhotoRow: View {
    let imageName: String?
    var exerciseID: UUID? = nil

    @Environment(\.modelContext) private var context
    @State private var customImages: [UIImage] = []

    private var urls: [URL] {
        ExerciseLibrary.imageURLs(forImageName: imageName)
    }

    private var hasAnyPhoto: Bool { !urls.isEmpty || !customImages.isEmpty }

    var body: some View {
        if hasAnyPhoto {
            HStack(spacing: CGFloat(LayoutMetrics.compactSpacing)) {
                ForEach(urls, id: \.self) { url in
                    photo(url)
                }
                ForEach(Array(customImages.enumerated()), id: \.offset) { _, image in
                    customPhoto(image)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Exercise demonstration"))
            .task(id: exerciseID) {
                guard let exerciseID else {
                    customImages = []
                    return
                }
                customImages = Self.loadCustomImages(id: exerciseID, context: context)
            }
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

    private func customPhoto(_ image: UIImage) -> some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: CGFloat(LayoutMetrics.artworkInlineHeight))
            .overlay {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.artworkCompactCornerRadius),
                                     style: .continuous))
    }

    @MainActor
    private static func loadCustomImages(id: UUID, context: ModelContext) -> [UIImage] {
        var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        guard let exercise = try? context.fetch(descriptor).first else { return [] }
        return exercise.customPhotoData.compactMap(UIImage.init(data:))
    }
}
