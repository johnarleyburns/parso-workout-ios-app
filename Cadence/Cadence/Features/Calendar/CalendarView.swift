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
/// a selected-day agenda, and edit/remove for any tapped scheduled item.
struct CalendarView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var settings
    @Environment(\.rootTabSelection) private var rootTabSelection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Query(sort: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                  SortDescriptor(\ScheduledWorkout.title)])
    private var scheduledWorkouts: [ScheduledWorkout]

    @State var month = CalendarMonth(containing: Date())
    @State var selectedDate = Calendar.current.startOfDay(for: Date())
    @State private var addTarget: CalendarAddTarget?
    @State private var scheduleFlow: CalendarScheduleFlow?
    @State var editTarget: CalendarEditTarget?
    @State private var rescheduleTarget: OccurrenceRescheduleTarget?
    @State private var scheduleActionError: String?
    @State private var scheduleRefreshToken = UUID()

    var calendar: Calendar { .current }

    private var snapshots: [ScheduledWorkoutSnapshot] {
        _ = scheduleRefreshToken
        return scheduledWorkouts.map(ScheduledWorkoutSnapshot.init(record:))
    }

    var occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]] {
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

    var selectedDayOccurrences: [ScheduledWorkoutOccurrence] {
        let day = calendar.startOfDay(for: selectedDate)
        return (occurrencesByDay[day] ?? []).sorted { $0.date < $1.date }
    }

    var body: some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        monthHeader
                        if dynamicTypeSize.isAccessibilitySize {
                            groupedAgenda
                        } else {
                            weekdayHeader
                            monthGrid
                            if !occurrencesByDay.isEmpty {
                                selectedAgenda
                            }
                        }
                        CalendarSkippedOccurrencesSection(
                            occurrences: skippedOccurrences) { occurrence in
                                restoreOccurrence(occurrence)
                            }
                        if occurrencesByDay.isEmpty && skippedOccurrences.isEmpty
                            && !dynamicTypeSize.isAccessibilitySize {
                            Text("No scheduled workouts this month")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityIdentifier("calendar.emptyMonth")
                        }
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                    .frame(maxWidth: DashboardLayoutPolicy.centeredMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .navigationTitle("Calendar")
            .navigationBarTitleDisplayMode(.large)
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
                changeMonth(month.previous(calendar: calendar))
            } label: {
                Image(systemName: "chevron.left")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Previous month"))
            .accessibilityIdentifier("calendar.previousMonth")

            Spacer(minLength: 0)
            Text(month.title(calendar: calendar))
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("calendar.monthTitle")
            Spacer(minLength: 0)

            Button {
                changeMonth(month.next(calendar: calendar))
            } label: {
                Image(systemName: "chevron.right")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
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
                Text(verbatim: symbol)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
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
        let occurrences = (occurrencesByDay[dayStart] ?? []).sorted { $0.date < $1.date }
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                selectedDate = dayStart
                addTarget = CalendarAddTarget(date: scheduledDefaultDate(on: date))
            } label: {
                Text(verbatim: "\(day)")
                    .cadenceFont(.bodyMedium)
                    .monospacedDigit()
                    .lineLimit(1)
                    .foregroundStyle(isToday ? CadenceTheme.accentText
                        : (inMonth ? CadenceTheme.textPrimary : CadenceTheme.textSecondary))
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Add workout on \(date.formatted(date: .abbreviated, time: .omitted))"))
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("calendar.day.\(Int(dayStart.timeIntervalSince1970))")

            HStack(spacing: 4) {
                ForEach(Array(occurrences.prefix(3))) { occurrence in
                    let category = CalendarCategory(occurrence)
                    Image(systemName: category.symbol)
                        .cadenceFont(.caption)
                        .foregroundStyle(category.tint)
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
                }
            }
            .frame(minHeight: 16, alignment: .leading)
            .accessibilityHidden(true)

            if occurrences.isEmpty {
                Button {
                    selectedDate = dayStart
                    addTarget = CalendarAddTarget(date: scheduledDefaultDate(on: date))
                } label: {
                    Color.clear
                        .frame(maxWidth: .infinity, minHeight: 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Add workout"))
                .accessibilityIdentifier("calendar.add.\(Int(dayStart.timeIntervalSince1970))")
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
        .background(inMonth ? CadenceTheme.surface : Color.clear,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isSelected ? CadenceTheme.accent : Color.clear, lineWidth: 1.5)
        }
        .opacity(inMonth ? 1 : 0.55)
    }

    func rescheduleOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
        Haptics.selection()
        rescheduleTarget = OccurrenceRescheduleTarget(
            recordID: occurrence.recordID,
            occurrenceDayKey: occurrence.occurrenceDayKey,
            title: occurrence.title,
            scheduledDate: occurrence.date)
    }

    func skipOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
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

    func restoreOccurrence(_ occurrence: ScheduledWorkoutOccurrence) {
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
