import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// The single "This Week" summary on Progress: three goal rings with aligned
/// value/goal and units. Incomplete totals stay neutral; a met goal gets a
/// success check so status is never communicated by colour alone.
struct ProgressWeeklyIntentCard: View {
    let display: WeeklyIntentDisplay
    @Environment(\.rootTabSelection) private var rootTabSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("This Week")
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            HStack(alignment: .center, spacing: 12) {
                WeeklyIntentRingsCard(display: display,
                                      tabSelection: rootTabSelection,
                                      compact: true)
                    .frame(width: CGFloat(ThisWeekCompactPresentation.ringDiameter),
                           height: CGFloat(ThisWeekCompactPresentation.ringDiameter))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(ThisWeekCompactPresentation.rows(from: display)) { row in
                        let met = isMet(row.kind)
                        let ringTint = CadenceTheme.weeklyTextTint(row.tintRole)
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(title(for: row.kind))
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(row.amountText)
                                    .cadenceFont(.bodyMonospaced)
                                    .foregroundStyle(met ? CadenceTheme.success : CadenceTheme.textPrimary)
                                Text(row.unitText)
                                    .cadenceFont(.captionSemibold)
                                    .textCase(.uppercase)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            if met {
                                Image(systemName: "checkmark.circle.fill")
                                    .cadenceFont(.captionSemibold)
                                    .foregroundStyle(CadenceTheme.success)
                                    .accessibilityHidden(true)
                            } else {
                                Image(systemName: "circle")
                                    .cadenceFont(.captionSemibold)
                                    .foregroundStyle(ringTint)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(Text(verbatim: met
                            ? String(localized: "Goal met ✓")
                            : String(localized: "In progress")))
                        .accessibilityIdentifier("progress.weeklyIntent.\(row.kind.rawValue)")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityIdentifier("progress.weeklyIntent")
    }

    private func isMet(_ kind: ThisWeekLegendKind) -> Bool {
        switch kind {
        case .strength: return display.strengthRing.normalizedProgress >= 1
        case .cardio: return display.cardioRing.normalizedProgress >= 1
        case .yoga: return display.yogaRing.normalizedProgress >= 1
        }
    }

    private func title(for kind: ThisWeekLegendKind) -> String {
        switch kind {
        case .strength: String(localized: "Strength")
        case .cardio: String(localized: "Cardio")
        case .yoga: String(localized: "Yoga")
        }
    }
}
