import SwiftUI

/// The contribution ask — a dismissible bottom card (never a full-screen
/// interstitial, never shown during a workout). Three actions: Support /
/// Maybe later / Don't ask again. Surfaced only from Home.
struct ContributionToast: View {
    let onSupport: () -> Void
    let onLater: () -> Void
    let onNever: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text("Enjoying Cladiron?")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
            Text("It's privacy-first and has no ads or subscriptions. An optional tip helps support continued development.")
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Support", action: onSupport)
                .buttonStyle(CadencePrimaryButtonStyle(minHeight: 44))
            HStack(spacing: CadenceTheme.rowGap) {
                Button("Maybe later", action: onLater)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
                Button("Don't ask again", action: onNever)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
        }
        .padding(CadenceTheme.cardInset)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
                .strokeBorder(CadenceTheme.separator, lineWidth: 1)
        }
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("contribution.toast")
    }
}
