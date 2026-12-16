import SwiftUI

/// One weekday toggle in the shared recurring-schedule editor.
struct ScheduleWeekdayCheckbox: View {
    let iso: Int
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        let calendar = Calendar.current
        let weekdayIndex = iso == 7 ? 1 : iso + 1
        let symbol = Array(calendar.veryShortWeekdaySymbols)[weekdayIndex - 1]
        let full = Array(calendar.weekdaySymbols)[weekdayIndex - 1]
        Button(action: onToggle) {
            VStack(spacing: 2) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(CadenceType.bodySemibold)
                Text(symbol)
                    .font(CadenceType.captionSemibold)
            }
            .frame(minWidth: 44, minHeight: 44)
            .foregroundStyle(isSelected ? CadenceTheme.accentText : .secondary)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: full))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("schedule.weekday.\(iso)")
    }
}
