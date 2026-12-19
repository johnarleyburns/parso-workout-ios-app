import SwiftUI
import CadenceCore
import CadenceExerciseImages
import CadencePhoneFeatures

/// One list row whose demonstration photos expand below the row. The content
/// supplies the existing label/action; the chevron is a separate 44 pt target
/// so opening the photo never changes what tapping the row already does.
struct ExercisePhotoExpansionRow<Content: View>: View {
    let imageName: String?
    let exerciseID: UUID?
    let customPhotoCount: Int
    let muscleRoles: MovementMuscleRoles?
    let isExpanded: Bool
    let accessibilityIdentifier: String
    let onToggle: () -> Void
    let content: Content
    @State private var compactThumbnail = false

    init(imageName: String?, exerciseID: UUID? = nil, customPhotoCount: Int = 0,
         muscleRoles: MovementMuscleRoles? = nil,
         isExpanded: Bool, accessibilityIdentifier: String,
         onToggle: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.imageName = imageName
        self.exerciseID = exerciseID
        self.customPhotoCount = customPhotoCount
        self.muscleRoles = muscleRoles
        self.isExpanded = isExpanded
        self.accessibilityIdentifier = accessibilityIdentifier
        self.onToggle = onToggle
        self.content = content()
    }

    private var hasPhoto: Bool {
        if customPhotoCount > 0 { return true }
        guard let imageName else { return false }
        return ExerciseImageCatalog.hasImages(forImageName: imageName)
    }

    private var hasDetail: Bool { hasPhoto || muscleRoles != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 4) {
                ExerciseThumbnail(
                    imageName: imageName,
                    exerciseID: exerciseID,
                    customPhotoCount: customPhotoCount,
                    compact: compactThumbnail,
                    slotID: "picker",
                    accessibilityIdentifierSuffix: exerciseID?.uuidString ?? imageName)
                    .padding(.trailing, 6)
                content
                if hasDetail {
                    Button(action: onToggle) {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(accessibilityIdentifier)
                    .accessibilityLabel(Text("Exercise details"))
                    .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
                }
            }
            if isExpanded {
                if hasPhoto {
                    ExercisePhotoRow(imageName: imageName, exerciseID: exerciseID,
                                     customPhotoCount: customPhotoCount)
                }
                if let muscleRoles {
                    ExerciseMuscleCoverageMiniView(direct: muscleRoles.direct,
                                                   indirect: muscleRoles.indirect)
                }
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            let compact = width > 0 && width < 300
            if compact != compactThumbnail { compactThumbnail = compact }
        }
    }
}
