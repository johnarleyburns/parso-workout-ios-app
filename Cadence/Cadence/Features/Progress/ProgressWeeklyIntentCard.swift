import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// The compact weekly ring summary that used to live on Home. Progress is now
/// the default place to answer "how is this week going?"; the muscle-coverage
/// detail sits immediately below it.
struct ProgressWeeklyIntentCard: View {
    let display: WeeklyIntentDisplay
    @Environment(\.rootTabSelection) private var rootTabSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("This Week")
                    .font(CadenceType.bodySemibold)
                Spacer()
                Text("Progress")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .center, spacing: 10) {
                WeeklyIntentRingsCard(display: display,
                                      tabSelection: rootTabSelection,
                                      compact: true)
                    .frame(width: CGFloat(ThisWeekCompactPresentation.ringDiameter),
                           height: CGFloat(ThisWeekCompactPresentation.ringDiameter))
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(ThisWeekCompactPresentation.rows(from: display)) { row in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(title(for: row.kind))
                                .font(CadenceType.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Text(row.amountText)
                                .font(CadenceType.title.monospacedDigit())
                                .foregroundStyle(CadenceTheme.weeklyTextTint(row.tintRole))
                            Text(row.unitText)
                                .font(CadenceType.captionSemibold)
                                .textCase(.uppercase)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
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

    private func title(for kind: ThisWeekLegendKind) -> String {
        switch kind {
        case .strength: String(localized: "Strength")
        case .cardio: String(localized: "Cardio")
        case .yoga: String(localized: "Yoga")
        }
    }
}
