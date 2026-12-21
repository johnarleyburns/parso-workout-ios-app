import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

extension CalendarView {
    func selectedAgenda(occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]]) -> some View {
        let day = calendar.startOfDay(for: selectedDate)
        let occurrences = (occurrencesByDay[day] ?? []).sorted { $0.date < $1.date }
        return VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(verbatim: RedesignCalendarPresenter.dayHeader(for: selectedDate,
                                                               calendar: calendar,
                                                               locale: .current))
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            if occurrences.isEmpty {
                Text("No planned workouts")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            } else {
                CalendarAgendaCard(
                    occurrences: occurrences,
                    onOpen: openOccurrence,
                    onReschedule: rescheduleOccurrence,
                    onSkip: skipOccurrence,
                    onRestore: restoreOccurrence)
            }
        }
    }

    func groupedAgenda(occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]]) -> some View {
        Group {
            if occurrencesByDay.isEmpty {
                Text("No scheduled workouts this month")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("calendar.emptyMonth")
            } else {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    ForEach(occurrencesByDay.keys.sorted(), id: \.self) { day in
                        let occurrences = (occurrencesByDay[day] ?? [])
                            .sorted { $0.date < $1.date }
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            Text(verbatim: RedesignCalendarPresenter.dayHeader(for: day,
                                                                               calendar: calendar,
                                                                               locale: .current))
                                .textCase(.uppercase)
                                .tracking(CadenceTheme.sectionLabelTracking)
                                .cadenceFont(.sectionLabel)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .accessibilityAddTraits(.isHeader)
                            CalendarAgendaCard(
                                occurrences: occurrences,
                                onOpen: openOccurrence,
                                onReschedule: rescheduleOccurrence,
                                onSkip: skipOccurrence,
                                onRestore: restoreOccurrence)
                        }
                    }
                }
            }
        }
    }

    func openOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
        selectedDate = calendar.startOfDay(for: occurrence.date)
        editTarget = CalendarEditTarget(id: occurrence.recordID)
    }

    func changeMonth(_ nextMonth: CalendarMonth) {
        withAnimation(reduceMotion ? nil : Animation.easeInOut(duration: 0.16)) {
            month = nextMonth
            selectedDate = defaultSelectedDate(for: nextMonth)
        }
    }

    func defaultSelectedDate(for month: CalendarMonth) -> Date {
        let today = calendar.startOfDay(for: Date())
        if month.contains(today, calendar: calendar) { return today }
        return calendar.startOfDay(for: month.monthStart(calendar: calendar))
    }

    func scheduleMenuButton(_ title: String,
                            kind: CalendarScheduleKind,
                            systemImage: String,
                            identifier: String) -> some View {
        Button {
            openSchedule(kind)
        } label: {
            Label(LocalizedStringKey(title), systemImage: systemImage)
        }
        .accessibilityIdentifier(identifier)
    }

    func activityRing(for activities: [RedesignCalendarActivity]) -> some View {
        let count = max(1, activities.count)
        return ZStack {
            ForEach(Array(activities.enumerated()), id: \.offset) { index, activity in
                Circle()
                    .trim(from: CGFloat(index) / CGFloat(count),
                          to: CGFloat(index + 1) / CGFloat(count))
                    .stroke(activityColor(activity),
                            style: StrokeStyle(lineWidth: 2, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
        }
    }

    private func activityColor(_ activity: RedesignCalendarActivity) -> Color {
        switch activity {
        case .strength: return CadenceTheme.strength
        case .cardio: return CadenceTheme.cardio
        case .yoga: return CadenceTheme.yoga
        case .other: return CadenceTheme.textSecondary
        }
    }

    /// Keeps the tapped calendar day and the current local time of day.
    func scheduledDefaultDate(on day: Date) -> Date {
        let time = calendar.dateComponents([.hour, .minute], from: Date())
        var comps = calendar.dateComponents([.year, .month, .day], from: day)
        comps.hour = time.hour
        comps.minute = time.minute
        comps.second = 0
        return ScheduledWorkoutDefaults.roundedToNearestQuarterHour(
            calendar.date(from: comps) ?? day, calendar: calendar)
    }
}
