import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

extension CalendarView {
    func selectedAgenda(occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]]) -> some View {
        let day = calendar.startOfDay(for: selectedDate)
        let occurrences = (occurrencesByDay[day] ?? []).sorted { $0.date < $1.date }
        return VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(selectedDate.formatted(date: .complete, time: .omitted))
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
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
                            Text(day.formatted(date: .complete, time: .omitted))
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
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


}
