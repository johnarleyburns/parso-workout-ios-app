import SwiftUI
import CadencePhoneFeatures

/// Visible, accessible explanation for an automatic inactivity pause (SPEC
/// §4.8 `CardioPaused`). The workout is never discarded; the user can resume
/// (or end) at any time.
struct AutoPausedBanner: View {
    let idPrefix: String
    var body: some View {
        CardioLiveBanner(text: Text(verbatim: RedesignCardioLivePresenter.autoPausedMessage),
                         identifier: "\(idPrefix).autoPaused")
    }
}

/// Something about the live workout the person needs to know now.
struct CardioLiveBanner: View {
    let text: Text
    let identifier: String
    var body: some View {
        text
            .cadenceFont(.bodySemibold)
            .foregroundStyle(CadenceTheme.warning)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CadenceTheme.warning.opacity(0.18),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(identifier)
    }
}
