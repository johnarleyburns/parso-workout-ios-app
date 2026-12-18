import SwiftUI
import CadencePhoneFeatures

/// One navigation-bar action rendered as an icon instead of text.
///
/// The toolbar itself owns Liquid Glass on iOS 26; adding a second
/// `glassEffect` here would draw a ring inside the system ring. Pre-iOS 26
/// therefore gets a material circular fallback, while iOS 26 uses the system
/// toolbar capsule. Actions still keep a 44 pt target and an explicit
/// VoiceOver label.
struct CadenceToolbarIconButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var tint: Color = CadenceTheme.accentText
    var isEnabled: Bool = true
    var role: ButtonRole?
    var accessibilityIdentifier: String?
    let action: () -> Void

    init(systemImage: String,
         label: LocalizedStringKey,
         tint: Color = CadenceTheme.accentText,
         isEnabled: Bool = true,
         role: ButtonRole? = nil,
         accessibilityIdentifier: String? = nil,
         action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.tint = tint
        self.isEnabled = isEnabled
        self.role = role
        self.accessibilityIdentifier = accessibilityIdentifier
        self.action = action
    }

    var body: some View {
        Button(role: role, action: action) {
            Image(systemName: systemImage)
                .font(CadenceType.bodySemibold)
                .foregroundStyle(isEnabled ? tint : CadenceTheme.textTertiary)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(ifPresent: accessibilityIdentifier)
        .cadenceToolbarGlassFallback(in: Circle())
    }
}

/// `EditButton` renders localized text. This replacement keeps the native
/// edit-mode toggle while showing the pencil/checkmark pair the toolbar audit
/// requires.
struct CadenceToolbarEditButton: View {
    var accessibilityIdentifier: String?
    @Environment(\.editMode) private var editMode

    private var isEditing: Bool { editMode?.wrappedValue.isEditing == true }

    var body: some View {
        CadenceToolbarIconButton(
            systemImage: isEditing ? "checkmark" : "pencil",
            label: isEditing ? LocalizedStringKey("Done") : LocalizedStringKey("Edit"),
            accessibilityIdentifier: accessibilityIdentifier) {
                withAnimation(.easeInOut(duration: 0.15)) {
                    editMode?.wrappedValue = isEditing ? .inactive : .active
                }
            }
    }
}

extension View {
    /// Apply an accessibility identifier only when the call site has one. Most
    /// toolbar controls keep their historical identifier; new icon-only
    /// controls do not invent a shared duplicate.
    @ViewBuilder
    func accessibilityIdentifier(ifPresent identifier: String?) -> some View {
        if let identifier {
            self.accessibilityIdentifier(identifier)
        } else {
            self
        }
    }
}
