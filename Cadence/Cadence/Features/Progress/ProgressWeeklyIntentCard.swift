import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// The single "This Week" summary on Progress: three goal rings with aligned
/// value/goal and units. Each name wears its own ring's color; the numbers
/// say how far along it is, so status is never communicated by colour alone.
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
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(title(for: row.kind))
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(WeeklyIntentRingsCard.ringColor(row.kind, row.tintRole))
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(row.amountText)
                                    .cadenceFont(.bodyMonospaced)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Text(row.unitText)
                                    .cadenceFont(.captionSemibold)
                                    .textCase(.uppercase)
                                    .foregroundStyle(CadenceTheme.textSecondary)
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
