import SwiftUI
import CadenceCore
import CadencePhoneFeatures

/// Compact Today row for a skipped occurrence so the user can restore it
/// without leaving Home.
struct HomeTodaySkippedScheduleRow: View {
    let item: HomeTodayScheduledItem
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Image(systemName: "minus.circle")
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text("Skipped today")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityIdentifier("home.scheduleToday.skipped")
                Text(item.title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Restore", action: onRestore)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.accentText)
                .padding(.horizontal, CadenceTheme.chipHorizontalInset)
                .frame(minHeight: CadenceTheme.chipTapHeight)
                .background(CadenceTheme.raisedSurface, in: Capsule())
                .overlay { Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1) }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.scheduleToday.skipped.restore")
        }
        .cadenceCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.scheduleToday.skippedRow")
    }
}
