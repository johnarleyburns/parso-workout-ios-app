import SwiftUI
import CadencePhoneFeatures

/// Canonical filter/selection pill. Every filter chip uses the same type,
/// height, radius, padding, and selected/unselected colour pair.
struct CadenceFilterPill: View {
    let title: String
    let isSelected: Bool
    var systemImage: String? = nil
    /// A shorter visual capsule for dense top-level pickers. The 44 pt tap
    /// target is preserved with vertical padding around the capsule.
    var compact = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: CGFloat(LayoutMetrics.inlineSpacing)) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(CadenceType.captionSemibold)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(compact ? CadenceType.captionSemibold : CadenceType.bodyMedium)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
            .padding(.horizontal, CGFloat(compact ? 10 : LayoutMetrics.chipHorizontalPadding))
            .frame(minHeight: CGFloat(compact ? 32 : LayoutMetrics.chipMinHeight))
            .background(
                isSelected ? CadenceTheme.accent : CadenceTheme.raisedSurface,
                in: Capsule())
            .overlay {
                if !isSelected {
                    Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1)
                }
            }
            .padding(.vertical, compact ? 6 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel(Text(title))
    }
}

/// The single primary/secondary action vocabulary for full-width and sheet
/// actions.
struct CadencePrimaryButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var minHeight: Double = LayoutMetrics.actionButtonHeight

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CadenceType.bodySemibold)
            .foregroundStyle(CadenceTheme.onAccent)
            .frame(maxWidth: .infinity, minHeight: CGFloat(minHeight))
            .background(tint ?? CadenceTheme.accent,
                        in: RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.actionButtonCornerRadius),
                                             style: .continuous))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(Rectangle())
    }
}

struct CadenceSecondaryButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var minHeight: Double = LayoutMetrics.actionButtonHeight

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CadenceType.bodySemibold)
            .foregroundStyle(tint ?? CadenceTheme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: CGFloat(minHeight))
            .background(CadenceTheme.raisedSurface,
                        in: RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.actionButtonCornerRadius),
                                             style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.actionButtonCornerRadius),
                                 style: .continuous)
                    .strokeBorder(CadenceTheme.separator, lineWidth: 1)
            }
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(Rectangle())
    }
}

/// A section heading with the VoiceOver header trait, so scrolling lists have
/// real structure instead of visually bold body text.
struct CadenceSectionHeader: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(CadenceType.bodySemibold)
            .foregroundStyle(CadenceTheme.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// The shared sheet title/dismiss chrome. Pair with `cadenceSheetChrome()`.
struct CadenceSheetHeader: View {
    let title: LocalizedStringKey
    var subtitle: String? = nil
    let onClose: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: CGFloat(LayoutMetrics.cardRowSpacing)) {
            VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.sheetHeaderSpacing)) {
                Text(title)
                    .font(CadenceType.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .font(CadenceType.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(CadenceType.bodySemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(minWidth: CGFloat(LayoutMetrics.sheetDismissMinSize),
                           minHeight: CGFloat(LayoutMetrics.sheetDismissMinSize))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
        }
    }
}

extension View {
    /// One presentation contract for the app's reference/action sheets.
    @ViewBuilder
    func cadenceSheetChrome() -> some View {
        presentationDragIndicator(.visible)
            .presentationCornerRadius(CGFloat(LayoutMetrics.sheetCornerRadius))
    }
}
