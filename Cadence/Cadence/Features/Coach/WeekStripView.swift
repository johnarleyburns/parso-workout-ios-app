import SwiftUI
import CadenceCore

struct WeekStripView: View {
    let plan: WeeklyPlan
    let balance: WeeklyBalance
    let preferences: CoachSchedulePreferences
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                HStack(spacing: CadenceTheme.rowGap) {
                    Text("This Week")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }

                HStack(spacing: 4) {
                    ForEach(plan.currentWeekDays) { day in
                        dayCell(day)
                    }
                }

                progressLine
                    .cadenceFont(.captionMedium)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceCard()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.weekStrip")
        .accessibilityLabel(weekStripAccessibilityLabel)
    }

    @ViewBuilder
    private func dayCell(_ day: WeeklyPlan.DayOutline) -> some View {
        let initial = calendarShort(for: day.date)
        VStack(spacing: 4) {
            Text(initial)
                .cadenceFont(.captionMedium)
                .foregroundStyle(day.isToday ? CadenceTheme.textPrimary : CadenceTheme.textSecondary)
                .frame(minWidth: 24)
            dayGlyph(day)
                .frame(width: 24, height: 24)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
        .background {
            if day.isToday {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(CadenceTheme.accent, lineWidth: 2)
            }
        }
        .accessibilityLabel(dayAccessibilityLabel(day))
    }

    @ViewBuilder
    private func dayGlyph(_ day: WeeklyPlan.DayOutline) -> some View {
        if day.isCompleted {
            ZStack {
                Circle()
                    .fill(CadenceTheme.success)
                    .frame(width: 22, height: 22)
                Image(systemName: "checkmark")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.onAccent)
            }
        } else if day.isToday {
            Circle()
                .stroke(CadenceTheme.accent, lineWidth: 2)
                .frame(width: 22, height: 22)
                .overlay {
                    Text(calendarDay(for: day.date))
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                }
        } else if day.isFuture, hasSessions(day) {
            Circle()
                .stroke(CadenceTheme.accent.opacity(0.35), lineWidth: 1.5)
                .frame(width: 22, height: 22)
        } else {
            Circle()
                .fill(CadenceTheme.raisedSurface)
                .frame(width: 6, height: 6)
        }
    }

    private func hasSessions(_ day: WeeklyPlan.DayOutline) -> Bool {
        day.sessions.contains { !$0.isRest || $0.kind == .rest }
    }

    @ViewBuilder
    private var progressLine: some View {
        let strengthDone = balance.strengthDays
        let cardioMinutes = Int(balance.loggedAerobicMinutes.rounded())
        CadenceFlowLayout(spacing: 4) {
            Text("\(strengthDone) strength")
            Text("·")
            Text("\(cardioMinutes) cardio min this week")
        }
    }

    private var weekStripAccessibilityLabel: String {
        let strengthDone = balance.strengthDays
        let cardioMinutes = Int(balance.loggedAerobicMinutes.rounded())
        let dayLabels = plan.currentWeekDays.map { dayAccessibilityLabel($0) }.joined(separator: ", ")
        return String(localized: "This week: \(strengthDone) strength days, \(cardioMinutes) cardio minutes. \(dayLabels)")
    }

    private func calendarShort(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEEE"
        return f.string(from: date)
    }

    private func calendarDay(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "d"
        return f.string(from: date)
    }

    private func dayAccessibilityLabel(_ day: WeeklyPlan.DayOutline) -> String {
        let f = DateFormatter()
        f.dateFormat = "EEEE"
        let name = f.string(from: day.date)
        if day.isCompleted {
            return String(localized: "\(name) completed")
        } else if day.isToday {
            return String(localized: "\(name) today")
        } else if day.isPast {
            return String(localized: "\(name) past")
        } else {
            let sessions = day.sessions.filter { !$0.isRest || $0.kind == .rest }
            if sessions.isEmpty {
                return String(localized: "\(name) rest")
            } else {
                let labels = sessions.map(\.label).joined(separator: ", ")
                return "\(name): \(labels)"
            }
        }
    }
}
