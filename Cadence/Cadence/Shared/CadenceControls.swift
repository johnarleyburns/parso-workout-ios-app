import SwiftUI
import CadencePhoneFeatures

/// Canonical filter/selection chip. Every filter chip uses the same type,
/// 32 pt visual height, 44 pt tap target, 12 pt horizontal inset and 8 pt gap.
/// Selected shows a checkmark plus tinted fill; selection is never colour-only.
struct CadenceFilterPill: View {
    let title: String
    let isSelected: Bool
    var systemImage: String? = nil
    /// Kept for source compatibility; the visual height and tap target are
    /// fixed by the redesign contract.
    var compact = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            HStack(spacing: 4) {
                if isSelected || systemImage != nil {
                    Image(systemName: isSelected ? "checkmark" : systemImage!)
                        .font(CadenceType.captionSemibold)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(CadenceType.bodyMedium)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? CadenceTheme.accentText : CadenceTheme.textPrimary)
            .padding(.horizontal, CadenceTheme.chipHorizontalInset)
            .frame(minHeight: CadenceTheme.chipVisualHeight)
            .background(
                isSelected ? CadenceTheme.accent.opacity(0.16) : CadenceTheme.raisedSurface,
                in: Capsule())
            .overlay {
                Capsule().strokeBorder(
                    isSelected ? CadenceTheme.accent : CadenceTheme.separator,
                    lineWidth: 1)
            }
            .frame(minHeight: CadenceTheme.chipTapHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityLabel(Text(title))
    }
}

/// Source-order wrapping chip row. Never scrolls horizontally or drops a chip.
struct CadenceFlowLayout: Layout {
    var spacing: CGFloat = CadenceTheme.chipGap

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxWidth = max(maxWidth, x - spacing)
        }
        return CGSize(width: min(maxWidth, width == .infinity ? maxWidth : width),
                      height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize,
                       subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// Primary filled capsule: 50 pt minimum height, 16 pt internal padding,
/// accent fill with semantic onAccent ink. Never white by default.
struct CadencePrimaryButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var minHeight: Double = max(CadenceTheme.actionMinHeight, LayoutMetrics.actionButtonHeight)
    var labelFont: Font = CadenceType.bodySemibold

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(labelFont)
            .foregroundStyle(tint == CadenceTheme.strength ? CadenceTheme.onStrength : CadenceTheme.onAccent)
            .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
            .frame(maxWidth: .infinity, minHeight: CGFloat(minHeight))
            .background(tint ?? CadenceTheme.accent, in: Capsule())
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(Capsule())
    }
}

/// Secondary raised capsule: same height and geometry as primary.
struct CadenceSecondaryButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var minHeight: Double = max(CadenceTheme.actionMinHeight, LayoutMetrics.actionButtonHeight)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(CadenceType.bodySemibold)
            .foregroundStyle(tint ?? CadenceTheme.textPrimary)
            .padding(.horizontal, CadenceTheme.actionHorizontalPadding)
            .frame(maxWidth: .infinity, minHeight: CGFloat(minHeight))
            .background(CadenceTheme.raisedSurface, in: Capsule())
            .overlay { Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1) }
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(Capsule())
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
                    .frame(minWidth: CadenceTheme.hitTarget,
                           minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
        }
    }
}

/// Bottom action bar contract: safeAreaInset bottom, opaque surface, separator,
/// 12 pt vertical padding and page gutters, 8 pt gap.
struct CadenceBottomBar<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var availableWidth: CGFloat = 0

    private var gutter: CGFloat {
        availableWidth >= 600 ? CadenceTheme.pagePaddingRegular : CadenceTheme.pagePaddingCompact
    }

    var body: some View {
        VStack(spacing: CadenceTheme.bottomBarGap) {
            Divider()
            content()
                .padding(.vertical, CadenceTheme.bottomBarVerticalPadding)
                .padding(.horizontal, gutter)
        }
        .background(CadenceTheme.surface)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            availableWidth = width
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
