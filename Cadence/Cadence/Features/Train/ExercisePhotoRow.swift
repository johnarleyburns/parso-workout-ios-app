import SwiftUI
import SwiftData
import CadenceCore
import CadenceExerciseImages
import CadencePhoneFeatures

/// The two ordered demonstration positions for an expanded exercise card or
/// an exercise-info surface. At the 390 pt reference width the two equal
/// columns are 161 × ~107 pt with an 8 pt gap. Both frames are always rendered:
/// a missing photo becomes a same-size neutral placeholder, never a collapsed
/// row. Images load asynchronously from `ExerciseImagePipeline` and never
/// change the row height, focus, rest deadline or dock position.
struct ExercisePhotoRow: View {
    let imageName: String?
    var exerciseID: UUID? = nil
    var customPhotoCount: Int = 0
    var slotPrefix: String = "exercise.photo"
    /// Fixed band height for the strength set card / exercise detail; nil
    /// keeps the existing 3:2 expanded-card geometry.
    var fixedHeight: CGFloat? = nil
    var allowsPhotoZoom: Bool = true

    @Environment(\.modelContext) private var context
    @Environment(\.displayScale) private var displayScale
    @State private var zoomed: ZoomedExercisePhoto?

    var body: some View {
        HStack(alignment: .top, spacing: ExerciseCardLayoutPolicy.photoSpacing) {
            ForEach(0..<2, id: \.self) { position in
                slot(position)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("\(slotPrefix).pair")
        .fullScreenCover(item: $zoomed) { item in
            ExercisePhotoZoomView(image: item.image,
                                  isStart: item.position == 0,
                                  onClose: { zoomed = nil })
        }
    }

    private var hasBundledMedia: Bool {
        guard let imageName, !imageName.isEmpty else { return false }
        return ExerciseImageCatalog.hasImages(forImageName: imageName)
    }

    private func hasMedia(at position: Int) -> Bool {
        customPhotoCount > position || hasBundledMedia
    }

    @ViewBuilder
    private func slot(_ position: Int) -> some View {
        if hasMedia(at: position) {
            photoSlot(position)
        } else {
            noPhotoFrame(position: position)
        }
    }

    private func photoSlot(_ position: Int) -> some View {
        slotContainer {
            GeometryReader { proxy in
                ExercisePhotoSlotContent(
                    request: ExerciseImageSlotRequest.photo(
                        slotID: "\(slotPrefix).\(position)",
                        exerciseID: exerciseID,
                        imageName: imageName,
                        customPhotoCount: customPhotoCount,
                        position: position,
                        pointWidth: Double(proxy.size.width),
                        pointHeight: Double(proxy.size.height),
                        scale: Double(displayScale)),
                    container: context.container,
                    position: position,
                    allowsZoom: allowsPhotoZoom,
                    onZoom: { image in
                        zoomed = ZoomedExercisePhoto(position: position, image: image)
                    })
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .clipped()
        .accessibilityIdentifier("\(slotPrefix).slot.\(position)")
    }

    private func noPhotoFrame(position: Int) -> some View {
        slotContainer {
            RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
                .fill(CadenceTheme.raisedSurface)
                .overlay {
                    Image(systemName: "photo")
                        .cadenceFont(.title)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(position == 0 ? Text("Start position") : Text("Finish position"))
        .accessibilityValue(Text("Image not available"))
        .accessibilityIdentifier("\(slotPrefix).placeholder.\(position)")
    }

    @ViewBuilder
    private func slotContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if let fixedHeight {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: max(1, fixedHeight))
                .overlay { content() }
        } else {
            Color.clear
                .aspectRatio(ExerciseCardLayoutPolicy.photoAspectRatio, contentMode: .fit)
                .overlay { content() }
        }
    }
}

private struct ZoomedExercisePhoto: Identifiable {
    let id = UUID()
    let position: Int
    let image: CGImage
}

private struct ExercisePhotoSlotContent: View {
    let request: ExerciseImageSlotRequest
    let container: ModelContainer?
    let position: Int
    let allowsZoom: Bool
    let onZoom: (CGImage) -> Void

    @State private var image: CGImage?
    @State private var loadedKey: String?

    var body: some View {
        interactiveContent
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabelText)
            .accessibilityValue(accessibilityValueText)
            .accessibilityAddTraits(accessibilityTraits)
            .accessibilityHint(allowsZoom ? Text("Enlarge photo") : Text(""))
            .accessibilityIdentifier(frameIdentifier)
            .task(id: request.cacheKey) {
                let next = request
                guard !Task.isCancelled else { return }
                let decoded = await ExerciseImagePipeline.shared.image(
                    for: next, container: container)
                guard !Task.isCancelled else { return }
                image = decoded
                loadedKey = next.cacheKey
            }
    }

    @ViewBuilder
    private var interactiveContent: some View {
        if allowsZoom {
            content
                .contentShape(Rectangle())
                .onTapGesture {
                    guard let image, loadedKey == request.cacheKey else { return }
                    Haptics.selection()
                    onZoom(image)
                }
        } else {
            content
        }
    }

    private var content: some View {
        ZStack {
            CadenceTheme.raisedSurface
            if let image, loadedKey == request.cacheKey {
                loadedImage(image)
            } else if loadedKey == request.cacheKey {
                unavailableImage
            }
        }
    }

    private func loadedImage(_ image: CGImage) -> some View {
        Image(decorative: image, scale: 1, orientation: .up)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
    }

    private var unavailableImage: some View {
        Image(systemName: "photo.badge.exclamationmark")
            .cadenceFont(.body)
            .foregroundStyle(CadenceTheme.textSecondary)
            .accessibilityHidden(true)
    }

    private var accessibilityLabelText: Text {
        position == 0 ? Text("Start position") : Text("Finish position")
    }

    private var accessibilityValueText: Text {
        loadedKey == request.cacheKey && image == nil
            ? Text("Image not available")
            : Text(verbatim: "")
    }

    private var accessibilityTraits: AccessibilityTraits {
        allowsZoom && image != nil && loadedKey == request.cacheKey
            ? .isButton : AccessibilityTraits()
    }

    private var frameIdentifier: String {
        "exercise.photo.frame.\(request.position)"
    }
}

/// Full-frame aspect-fit photo viewer with pinch zoom for the expanded card.
private struct ExercisePhotoZoomView: View {
    let image: CGImage
    let isStart: Bool
    let onClose: () -> Void
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(decorative: image, scale: 1, orientation: .up)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale)
                .gesture(
                    MagnifyGesture()
                        .onChanged { value in
                            scale = min(4, max(1, lastScale * value.magnification))
                        }
                        .onEnded { _ in
                            lastScale = scale
                        })
                .accessibilityLabel(isStart
                                    ? Text("Start position")
                                    : Text("Finish position"))
                .accessibilityIdentifier("exercise.photo.zoom.image")
            VStack {
                HStack {
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Close"))
                    .accessibilityIdentifier("exercise.photo.zoom.close")
                    .padding()
                }
                Spacer()
            }
        }
    }
}
