import SwiftUI
import CadencePhoneFeatures

/// Shared redesign controls (SPEC §3). Screens compose these instead of
/// re-declaring button, section-label, row, or sheet chrome so the token
/// contract stays in one place. All controls keep a 44 pt minimum target and an
/// explicit VoiceOver label where the visible content is icon-only.

/// Full-width primary capsule action: 60 pt minimum height, 20 pt bold label,
/// semantic on-accent ink, and a black-on-accent pairing.
struct CadencePrimaryButton: View {
    let title: LocalizedStringKey
    var systemImage: String? = nil
    var tint: Color? = nil
    var isEnabled: Bool = true
    let action: () -> Void

    init(title: LocalizedStringKey,
         systemImage: String? = nil,
         tint: Color? = nil,
         isEnabled: Bool = true,
         action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(CadencePrimaryButtonStyle(
            tint: tint ?? CadenceTheme.strength,
            minHeight: Double(CadenceTheme.primaryButtonHeight),
            labelFont: CadenceType.primaryAction))
        .disabled(!isEnabled)
        .accessibilityLabel(Text(title))
    }
}

/// Circular icon action: 44 x 44 pt on the card surface. Icon-only controls
/// always carry an explicit accessibility label.
struct CadenceCircleButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var tint: Color = CadenceTheme.textPrimary
    var isEnabled: Bool = true
    var accessibilityIdentifier: String? = nil
    let action: () -> Void

    init(systemImage: String,
         label: LocalizedStringKey,
         tint: Color = CadenceTheme.textPrimary,
         isEnabled: Bool = true,
         accessibilityIdentifier: String? = nil,
         action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.tint = tint
        self.isEnabled = isEnabled
        self.accessibilityIdentifier = accessibilityIdentifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(isEnabled ? tint : CadenceTheme.textTertiary)
                .frame(width: CadenceTheme.circleButtonDiameter,
                       height: CadenceTheme.circleButtonDiameter)
                .background(CadenceTheme.card, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
        .accessibilityIdentifier(ifPresent: accessibilityIdentifier)
    }
}

/// Uppercase section heading: 13 pt semibold, 0.08 em tracking, secondary ink,
/// and the VoiceOver header trait.
struct CadenceSectionLabel: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .textCase(.uppercase)
            .tracking(CadenceTheme.sectionLabelTracking)
            .cadenceFont(.sectionLabel)
            .foregroundStyle(CadenceTheme.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Shared grouped row: optional leading icon and tint, title, optional
/// subtitle, optional trailing value, and optional chevron. With an action it
/// renders as a full-width plain button with at least a 52 pt row target.
struct CadenceRow: View {
    let title: LocalizedStringKey
    var subtitle: String? = nil
    var systemImage: String? = nil
    var iconTint: Color = CadenceTheme.accentText
    var value: String? = nil
    var showsChevron: Bool = true
    var showsCardBackground: Bool = true
    var action: (() -> Void)? = nil

    var body: some View {
        Group {
            if let action {
                Button(action: action) {
                    rowContent
                }
                .buttonStyle(.plain)
            } else {
                rowContent
            }
        }
        .background {
            if showsCardBackground {
                RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                 style: .continuous)
                    .fill(CadenceTheme.card)
            }
        }
    }

    private var rowContent: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            if let systemImage {
                Image(systemName: systemImage)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(iconTint)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let value, !value.isEmpty {
                Text(verbatim: value)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .padding(.vertical, CadenceTheme.rowVerticalPadding)
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
    }
}

/// Sheet container chrome: 32 pt top radius, 38 x 5 grabber, shared header
/// with an accessible close action, and canvas background. Pair the content
/// with the standard row/primary controls.
struct CadenceSheet<Content: View>: View {
    let title: LocalizedStringKey
    var subtitle: String? = nil
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content

    init(title: LocalizedStringKey,
         subtitle: String? = nil,
         onClose: @escaping () -> Void,
         @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.onClose = onClose
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(CadenceTheme.elevated)
                .frame(width: CadenceTheme.sheetGrabberWidth,
                       height: CadenceTheme.sheetGrabberHeight)
                .frame(maxWidth: .infinity)
                .padding(.top, CGFloat(LayoutMetrics.compactSpacing))
                .accessibilityHidden(true)
            CadenceSheetHeader(title: title, subtitle: subtitle, onClose: onClose)
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CGFloat(LayoutMetrics.compactSpacing))
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(CadenceTheme.sheetTopRadius)
    }
}
