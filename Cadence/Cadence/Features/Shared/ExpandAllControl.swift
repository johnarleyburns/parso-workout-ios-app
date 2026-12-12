import SwiftUI
import CadencePhoneFeatures

/// Shared "Expand all / Collapse all" control for photo-expandable lists.
/// Keeping one control in one place is what makes the Yoga, routine, and Find
/// surfaces feel like the same pattern.
struct ExpandAllControl: View {
    let allExpanded: Bool
    let identifier: String
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            Text(allExpanded ? LocalizedStringKey("Collapse all")
                             : LocalizedStringKey("Expand all"))
                .font(CadenceType.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .frame(minHeight: CGFloat(LayoutMetrics.chipMinHeight))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
