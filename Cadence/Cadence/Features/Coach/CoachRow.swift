import SwiftUI
import CadenceCore

/// The ambient coach surface (coach-surface-design.md §3): a compact, directory-style
/// row — not a promo card — placed below the user's own data on Home. When a live
/// coach observation is available it expands to two lines showing that insight
/// (the amendment: insights are always shown; only the upsell CTA is paced).
struct CoachRow: View {
    /// The continuously-updated observation, if any.
    let topInsight: Insight?
    var onTap: () -> Void
    var onHide: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: CadenceTheme.rowGap) {
                Image(systemName: "leaf.fill")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(width: CadenceTheme.rowIconColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    if let topInsight {
                        Text("Coach noticed")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text(topInsight.title)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Coach")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text("Builds and adjusts your program")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
            .cadenceCard()
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { onTap() } label: { Label("Learn more", systemImage: "info.circle") }
            Button(role: .destructive) { onHide() } label: {
                Label("Hide Coach offers", systemImage: "eye.slash")
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(topInsight == nil ? "coach.row" : "coach.row.insight")
        .accessibilityLabel(topInsight == nil
            ? "Coach — builds and adjusts your program"
            : "Coach noticed: \(topInsight?.title ?? "")")
        .accessibilityHint("Opens the Coach preview")
    }
}
