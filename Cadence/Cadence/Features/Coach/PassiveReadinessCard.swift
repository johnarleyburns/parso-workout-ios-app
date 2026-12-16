import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Home Coach-card line surfacing the passive-readiness signal (HRV/sleep/RHR) with
/// tappable citations. The copy + citation IDs come from `PassiveReadinessPresenter`
/// (headless, tested); this view only renders them via `CoachSourcesLink`.
struct PassiveReadinessCard: View {
    let display: PassiveReadinessPresenter.Display

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowTextGap) {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(CadenceTheme.accentText)
                    .accessibilityHidden(true)
                Text(display.message)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if display.promptCheckIn {
                Text("20 seconds to tell the coach how you feel? Your check-in always wins over these signals.")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            CoachSourcesLink(citationIds: display.citationIds, identifier: "coach.passiveReadiness.science")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("coach.passiveReadiness")
    }
}
