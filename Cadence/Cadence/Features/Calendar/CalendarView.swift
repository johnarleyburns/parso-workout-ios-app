import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct CalendarAddTarget: Identifiable {
    let id = UUID()
    let date: Date
}

struct CalendarEditTarget: Identifiable {
    let id: UUID
}

struct CalendarScheduleFlow: Identifiable {
    let id = UUID()
    let kind: CalendarScheduleKind
    let initialDate: Date
}

/// Phone Calendar tab. Month view by default with back/forward month
/// navigation, scheduled workout occurrences, an unscheduled-day add popup,
/// and edit/remove for any tapped scheduled item.
struct CalendarView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(\.rootTabSelection) private var rootTabSelection
    @Query(sort: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                  SortDescriptor(\ScheduledWorkout.title)])
    private var scheduledWorkouts: [ScheduledWorkout]

    @State private var month = CalendarMonth(containing: Date())
    @State private var addTarget: CalendarAddTarget?
    @State private var scheduleFlow: CalendarScheduleFlow?
    @State private var editTarget: CalendarEditTarget?
    @State private var rescheduleTarget: OccurrenceRescheduleTarget?
    @State private var scheduleActionError: String?
    @State private var scheduleRefreshToken = UUID()

    private var calendar: Calendar { .current }

    private var snapshots: [ScheduledWorkoutSnapshot] {
        _ = scheduleRefreshToken
        return scheduledWorkouts.map(ScheduledWorkoutSnapshot.init(record:))
    }

    private var occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]] {
        ScheduledWorkoutOccurrencePresenter.dayMap(records: snapshots,
                                                   in: month,
                                                   calendar: calendar)
    }

    private var skippedOccurrences: [ScheduledWorkoutOccurrence] {
        _ = scheduleRefreshToken
        return ScheduledWorkoutOccurrencePresenter.skippedMonthOccurrences(
            records: snapshots, in: month, calendar: calendar)
    }

    private var gridColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    monthHeader
                    weekdayHeader
                    monthGrid
                    CalendarSkippedOccurrencesSection(
                        occurrences: skippedOccurrences) { occurrence in
                            restoreOccurrence(occurrence)
                        }
                    if occurrencesByDay.isEmpty && skippedOccurrences.isEmpty {
                        Text("No scheduled workouts this month")
                            .font(CadenceType.body)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                            .accessibilityIdentifier("calendar.emptyMonth")
                    }
                }
                .padding(CGFloat(LayoutMetrics.pagePadding))
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background { CadenceGlassBackdrop(tint: .green) }
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceToolbarIconButton(systemImage: "plus", label: "Add workout") {
                        addTarget = CalendarAddTarget(date: displayedMonthDefaultDate())
                    }
                    .accessibilityIdentifier("calendar.addWorkout")
                }
            }
            .confirmationDialog(
                "Choose what to schedule",
                isPresented: Binding(
                    get: { addTarget != nil },
                    set: { if !$0 { addTarget = nil } }),
                presenting: addTarget
            ) { target in
                Button("Strength routine") {
                    scheduleFlow = CalendarScheduleFlow(kind: .strength,
                                                        initialDate: target.date)
                    addTarget = nil
                }
                .accessibilityIdentifier("calendar.add.strength")
                Button("Yoga routine") {
                    scheduleFlow = CalendarScheduleFlow(kind: .yoga,
                                                        initialDate: target.date)
                    addTarget = nil
                }
                .accessibilityIdentifier("calendar.add.yoga")
                Button("Cardio workout") {
                    scheduleFlow = CalendarScheduleFlow(kind: .cardio,
                                                        initialDate: target.date)
                    addTarget = nil
                }
                .accessibilityIdentifier("calendar.add.cardio")
                Button("Cancel", role: .cancel) { addTarget = nil }
            } message: { _ in
                Text("Pick a day and time for this workout.")
            }
            .sheet(item: $scheduleFlow) { flow in
                CalendarScheduleFlowView(kind: flow.kind,
                                         initialDate: flow.initialDate,
                                         onFinished: {
                                             scheduleFlow = nil
                                             rootTabSelection.wrappedValue = .calendar
                                         })
                    .environment(settings)
                    .environment(\.rootTabSelection, rootTabSelection)
                    .environment(\.modelContext, context)
            }
            .sheet(item: $editTarget) { target in
                if let record = scheduledWorkouts.first(where: { $0.id == target.id }) {
                    CalendarEditScheduleView(
                        recordID: record.id,
                        title: record.title,
                        payloadData: record.payloadData,
                        payloadVersion: record.payloadVersion,
                        scheduledDate: record.scheduledDate,
                        durationMinutes: record.durationMinutes,
                        repeatWeekdays: record.repeatWeekdays,
                        timeZoneIdentifier: record.timeZoneIdentifier,
                        repeatEndDayKey: record.repeatEndDayKey,
                        onFinished: { editTarget = nil })
                        .environment(settings)
                        .environment(\.modelContext, context)
                } else {
                    ContentUnavailableView(
                        "Scheduled workout unavailable",
                        systemImage: "calendar.badge.exclamationmark",
                        description: Text("This scheduled workout is no longer available."))
                }
            }
            .sheet(item: $rescheduleTarget) { target in
                OccurrenceRescheduleView(target: target) {
                    rescheduleTarget = nil
                }
                .environment(\.modelContext, context)
            }
            .alert("Schedule", isPresented: Binding(
                get: { scheduleActionError != nil },
                set: { if !$0 { scheduleActionError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(scheduleActionError ?? "")
            }
            .accessibilityIdentifier("calendar.root")
        }
        .onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutChanged)) { _ in
            scheduleRefreshToken = UUID()
        }
        .onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutCreated)) { _ in
            scheduleRefreshToken = UUID()
        }
    }

    private var monthHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    month = month.previous(calendar: calendar)
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(CadenceType.bodySemibold)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Previous month"))
            .accessibilityIdentifier("calendar.previousMonth")

            Spacer(minLength: 0)
            Text(month.title(calendar: calendar))
                .font(CadenceType.title)
                .accessibilityIdentifier("calendar.monthTitle")
            Spacer(minLength: 0)

            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    month = month.next(calendar: calendar)
                }
            } label: {
                Image(systemName: "chevron.right")
                    .font(CadenceType.bodySemibold)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Next month"))
            .accessibilityIdentifier("calendar.nextMonth")
        }
    }

    private var weekdayHeader: some View {
        LazyVGrid(columns: gridColumns, spacing: 4) {
            let symbols = month.weekdaySymbols(calendar: calendar)
            ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private var monthGrid: some View {
        LazyVGrid(columns: gridColumns, spacing: 6) {
            ForEach(month.dates(calendar: calendar), id: \.self) { date in
                dayCell(date)
            }
        }
    }

    private func dayCell(_ date: Date) -> some View {
        let day = calendar.component(.day, from: date)
        let inMonth = month.contains(date, calendar: calendar)
        let dayStart = calendar.startOfDay(for: date)
        let occurrences = occurrencesByDay[dayStart] ?? []
        let isToday = calendar.isDateInToday(date)
        return VStack(alignment: .leading, spacing: 3) {
            Button {
                addTarget = CalendarAddTarget(date: scheduledDefaultDate(on: date))
            } label: {
                Text("\(day)")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(isToday ? CadenceTheme.accentText
                        : (inMonth ? Color.primary : Color.secondary.opacity(0.55)))
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Add workout on \(date.formatted(date: .abbreviated, time: .omitted))"))
            .accessibilityIdentifier("calendar.day.\(Int(dayStart.timeIntervalSince1970))")

            ForEach(occurrences) { occurrence in
                Button {
                    editTarget = CalendarEditTarget(id: occurrence.recordID)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(occurrence.title)
                            .font(CadenceType.caption)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        if occurrence.isRepeating {
                            Image(systemName: "repeat")
                                .font(CadenceType.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CadenceTheme.accent.opacity(0.14),
                                in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Reschedule") { rescheduleOccurrence(occurrence) }
                    if occurrence.canSkipOccurrence {
                        Button("Skip") { skipOccurrence(occurrence) }
                    }
                    if occurrence.canRestoreOccurrence {
                        Button("Restore") { restoreOccurrence(occurrence) }
                    }
                    Button("Edit schedule") {
                        editTarget = CalendarEditTarget(id: occurrence.recordID)
                    }
                }
                .accessibilityLabel(Text("\(occurrence.title), \(occurrence.date.formatted(date: .omitted, time: .shortened))"))
                .accessibilityIdentifier("calendar.item.\(occurrence.id)")
            }

            if occurrences.isEmpty {
                Button {
                    addTarget = CalendarAddTarget(date: scheduledDefaultDate(on: date))
                } label: {
                    Color.clear
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Add workout"))
                .accessibilityIdentifier("calendar.add.\(Int(dayStart.timeIntervalSince1970))")
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .topLeading)
        .background(inMonth ? Color.primary.opacity(0.04) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 10))
        .opacity(inMonth ? 1 : 0.55)
    }

    private func rescheduleOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
        Haptics.selection()
        rescheduleTarget = OccurrenceRescheduleTarget(
            recordID: occurrence.recordID,
            occurrenceDayKey: occurrence.occurrenceDayKey,
            title: occurrence.title,
            scheduledDate: occurrence.date)
    }

    private func skipOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
        Haptics.selection()
        do {
            guard try ScheduledWorkoutStore.skipOccurrence(
                recordID: occurrence.recordID,
                occurrenceDayKey: occurrence.occurrenceDayKey,
                in: context) else {
                scheduleActionError = String(localized: "This scheduled workout could not be updated.")
                return
            }
            NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                            object: occurrence.recordID)
        } catch {
            scheduleActionError = error.localizedDescription
        }
    }

    private func restoreOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
        Haptics.selection()
        do {
            guard try ScheduledWorkoutStore.restoreOccurrence(
                recordID: occurrence.recordID,
                occurrenceDayKey: occurrence.occurrenceDayKey,
                in: context) else {
                scheduleActionError = String(localized: "This scheduled workout could not be updated.")
                return
            }
            NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                            object: occurrence.recordID)
        } catch {
            scheduleActionError = error.localizedDescription
        }
    }

    /// Keeps the toolbar add flow in the month the user is viewing so the new
    /// schedule appears immediately, including far-future race months.
    private func displayedMonthDefaultDate() -> Date {
        let now = ScheduledWorkoutDefaults.defaultDate(calendar: calendar)
        if month.contains(now, calendar: calendar) { return now }
        let start = month.monthStart(calendar: calendar)
        return scheduledDefaultDate(on: start)
    }

    /// Keeps the tapped calendar day and the current local time of day.
    private func scheduledDefaultDate(on day: Date) -> Date {
        let time = calendar.dateComponents([.hour, .minute], from: Date())
        var comps = calendar.dateComponents([.year, .month, .day], from: day)
        comps.hour = time.hour
        comps.minute = time.minute
        comps.second = 0
        return ScheduledWorkoutDefaults.roundedToNearestQuarterHour(
            calendar.date(from: comps) ?? day, calendar: calendar)
    }
}
