import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Shared leading movement photograph used by every exercise row. It reserves
/// its exact slot before loading, mirrors naturally in RTL layouts through the
/// caller's leading HStack, and falls back to an equipment symbol in the same
/// bounds when media is unavailable.
struct ExerciseThumbnail: View {
    let imageName: String?
    let exerciseID: UUID?
    var customPhotoCount: Int = 0
    var compact: Bool = false
    var customSize: CGFloat? = nil
    var slotID: String = "row"
    var onOpenDetails: (() -> Void)? = nil
    var accessibilityIdentifierSuffix: String? = nil

    @Environment(\.modelContext) private var context
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?
    @State private var loadedKey: String?

    private var layout: ExerciseThumbnailLayout {
        ExerciseThumbnailLayout.resolve(compact: compact)
    }

    private var hasMedia: Bool {
        !(imageName ?? "").isEmpty || customPhotoCount > 0
    }

    private var request: ExerciseImageSlotRequest {
        ExerciseImageSlotRequest.thumbnail(
            slotID: slotID,
            exerciseID: exerciseID,
            imageName: imageName,
            customPhotoCount: customPhotoCount,
            compact: compact,
            scale: Double(displayScale),
            dimension: customSize.map(Double.init))
    }

    var body: some View {
        Group {
            if let onOpenDetails {
                Button {
                    Haptics.selection()
                    onOpenDetails()
                } label: {
                    tile
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Exercise details"))
                .accessibilityAddTraits(.isButton)
            } else {
                tile
                    .accessibilityLabel(Text("Exercise demonstration"))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(thumbnailIdentifier)
        .task(id: request.cacheKey) {
            let next = request
            if image == nil || loadedKey != next.cacheKey {
                image = nil
            }
            guard hasMedia else {
                loadedKey = next.cacheKey
                return
            }
            let decoded = await ExerciseImagePipeline.shared.image(
                for: next, container: context.container)
            guard !Task.isCancelled else { return }
            image = decoded
            loadedKey = next.cacheKey
        }
    }

    private var tile: some View {
        ZStack {
            RoundedRectangle(cornerRadius: layout.cornerRadius, style: .continuous)
                .fill(CadenceTheme.raisedSurface)
            if let image, loadedKey == request.cacheKey {
                Image(decorative: image, scale: 1, orientation: .up)
                    .resizable()
                    .scaledToFit()
                    .padding(2)
            } else if !hasMedia || loadedKey == request.cacheKey {
                Image(systemName: "dumbbell")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: customSize ?? CGFloat(layout.width),
               height: customSize ?? CGFloat(layout.height))
        .clipShape(RoundedRectangle(cornerRadius: layout.cornerRadius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: layout.cornerRadius, style: .continuous))
    }

    private var thumbnailIdentifier: String {
        let suffix = accessibilityIdentifierSuffix
            ?? exerciseID?.uuidString
            ?? imageName
            ?? "none"
        return "exercise.thumbnail.\(slotID).\(suffix)"
    }
}
