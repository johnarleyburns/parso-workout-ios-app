import SwiftUI
import CadenceCore
import CadenceExerciseImages

/// One list row whose demonstration photos expand below the row. The content
/// supplies the existing label/action; the chevron is a separate 44 pt target
/// so opening the photo never changes what tapping the row already does.
struct ExercisePhotoExpansionRow<Content: View>: View {
    let imageName: String?
    let isExpanded: Bool
    let accessibilityIdentifier: String
    let onToggle: () -> Void
    let content: Content

    init(imageName: String?, isExpanded: Bool, accessibilityIdentifier: String,
         onToggle: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.imageName = imageName
        self.isExpanded = isExpanded
        self.accessibilityIdentifier = accessibilityIdentifier
        self.onToggle = onToggle
        self.content = content()
    }

    private var hasPhoto: Bool {
        guard let imageName else { return false }
        return !ExerciseLibrary.imageURLs(forImageName: imageName).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 4) {
                content
                if hasPhoto {
                    Button(action: onToggle) {
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(CadenceType.captionSemibold)
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(accessibilityIdentifier)
                    .accessibilityLabel(Text("Exercise demonstration"))
                    .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
                }
            }
            if isExpanded && hasPhoto {
                ExercisePhotoRow(imageName: imageName)
            }
        }
    }
}
