import SwiftUI
import CadenceCore

/// Summary metrics for one recorded cardio workout. Values keep their units
/// beside them and wrap into two columns when the available width allows.
struct CardioSummaryMetricsView: View {
    let dateText: String
    let durationText: String
    let lapsText: String?
    let distanceText: String?
    let paceText: String?
    let avgHRText: String?
    let maxHRText: String?
    let sourceText: String
    let sourceDetailText: String?
    let sourceAccessibilityLabel: String?
    let sourceDetailAccessibilityLabel: String?

    private var metrics: [(label: LocalizedStringKey, value: String)] {
        var rows: [(LocalizedStringKey, String)] = [
            ("Duration", durationText)
        ]
        if let lapsText {
            rows.append(("Laps", lapsText))
        } else if let distanceText {
            rows.append(("Distance", distanceText))
            if let paceText { rows.append(("Pace", paceText)) }
        }
        if let avgHRText { rows.append(("Avg HR", avgHRText)) }
        if let maxHRText { rows.append(("Max HR", maxHRText)) }
        return rows
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(dateText)
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 12)],
                      alignment: .leading, spacing: 12) {
                ForEach(Array(metrics.enumerated()), id: \.offset) { _, metric in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(metric.label)
                            .font(CadenceType.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Text(metric.value)
                            .font(CadenceType.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight,
                           alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(CadenceTheme.raisedSurface,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                    Text("Source")
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Spacer(minLength: 8)
                    Text(sourceText)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityLabel(sourceAccessibilityLabel ?? sourceText)
                if let sourceDetailText {
                    HStack(alignment: .firstTextBaseline, spacing: CadenceTheme.rowGap) {
                        Text("Recorded by")
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Spacer(minLength: 8)
                        Text(sourceDetailText)
                            .foregroundStyle(CadenceTheme.textPrimary)
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityLabel(sourceDetailAccessibilityLabel ?? sourceDetailText)
                }
            }
            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
