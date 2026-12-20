import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Weekly completion strip shown in Today's fixed secondary slot. The slot
/// owns the reserved height so swapping to the scheduled-alternative card
/// never moves the Start a workout controls.
struct HomeWeeklyCompletionStrip: View {
    let weekStart: Date
    let strength: Int
    let cardio: Int
    let yoga: Int
    let completedDayOffsets: Set<Int>
    let onProgress: () -> Void
    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("EEE")
        return formatter
    }()
    private var calendar: Calendar { MondayFirstCalendar.make() }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text("This week")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                Button(action: onProgress) {
                    HStack(spacing: 2) {
                        Text("Progress")
                        Image(systemName: "chevron.right")
                            .cadenceFont(.caption)
                            .accessibilityHidden(true)
                    }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: 24)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.week.progress")
            }
            HStack(alignment: .top, spacing: 6) {
                ForEach(0..<7, id: \.self) { offset in
                    let day = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                    let active = completedDayOffsets.contains(offset)
                    VStack(spacing: 4) {
                        Capsule()
                            .fill(active ? CadenceTheme.accent : CadenceTheme.separator)
                            .frame(height: 4)
                        Text(dayLabel(day))
                            .cadenceFont(.caption)
                            .lineLimit(1)
                            .foregroundStyle(active ? CadenceTheme.textPrimary : CadenceTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .background(CadenceTheme.cardBackground,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("This week: \(strength) strength, \(cardio) cardio, \(yoga) yoga"))
        .accessibilityIdentifier("home.week.completionStrip")
    }

    private func dayLabel(_ date: Date) -> String {
        Self.weekdayFormatter.string(from: date)
    }
}

enum MondayFirstCalendar {
    static func make() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }
}
