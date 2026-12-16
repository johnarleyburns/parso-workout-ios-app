import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Compact Today row for a skipped occurrence so the user can restore it
/// without leaving Home.
struct HomeTodaySkippedScheduleRow: View {
    let item: HomeTodayScheduledItem
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "minus.circle")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Skipped today")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("home.scheduleToday.skipped")
                Text(item.title)
                    .font(CadenceType.bodyMedium)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button("Restore", action: onRestore)
                .font(CadenceType.captionSemibold)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityIdentifier("home.scheduleToday.skipped.restore")
        }
        .padding(CGFloat(LayoutMetrics.cardPadding))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.04),
                    in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.scheduleToday.skippedRow")
    }
}
