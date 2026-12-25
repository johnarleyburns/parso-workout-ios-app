import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// When a workout happened, its figures, and which app recorded it.
struct CardioSummaryMetricsView: View {
    let dateText: String
    let metrics: [ActivityMetric]
    let type: CardioType
    let sourceText: String
    let sourceDetailText: String?
    let sourceAccessibilityLabel: String?
    let sourceDetailAccessibilityLabel: String?

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(dateText)
                .font(CadenceType.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            ActivityMetricsView(metrics: metrics, type: type)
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
