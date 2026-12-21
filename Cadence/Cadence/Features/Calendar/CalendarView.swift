import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct CalendarEditTarget: Identifiable {
    let id: UUID
}

struct CalendarScheduleFlow: Identifiable {
    let id = UUID()
    let kind: CalendarScheduleKind
    let initialDate: Date
}

/// Phone Calendar tab (SPEC §4.10). Month grid with activity-colored rings,
/// selected day in white, agenda below, circular add and Settings actions.
/// Tapping a day only selects it; "+" opens the Schedule flow.
struct CalendarView: View {
    @Environment(\.modelContext) var context
    @Environment(AppSettings.self) private var settings
    @Environment(\.rootTabSelection) private var rootTabSelection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Query(sort: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                  SortDescriptor(\ScheduledWorkout.title)])
    private var scheduledWorkouts: [ScheduledWorkout]

    @State var month = CalendarMonth(containing: Date())
    @State var selectedDate = Calendar.current.startOfDay(for: Date())
    @State private var scheduleFlow: CalendarScheduleFlow?
    @State var editTarget: CalendarEditTarget?
    @State private var rescheduleTarget: OccurrenceRescheduleTarget?
    @State var scheduleActionError: String?
    @State private var scheduleRefreshToken = UUID()
    @State private var settingsPresented = false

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
        let occurrences = occurrencesByDay
        let skipped = skippedOccurrences
        let gridDates = dynamicTypeSize.isAccessibilitySize ? [] : month.dates(calendar: calendar)
        let weekdaySymbols = dynamicTypeSize.isAccessibilitySize ? [] : month.weekdaySymbols(calendar: calendar)
        let monthTitle = month.title(calendar: calendar)
        return NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        calendarTopHeader
                        monthHeader(title: monthTitle)
                        if dynamicTypeSize.isAccessibilitySize {
                            groupedAgenda(occurrencesByDay: occurrences)
                        } else {
                            weekdayHeader(symbols: weekdaySymbols)
                            monthGrid(dates: gridDates, occurrencesByDay: occurrences)
                            if !occurrences.isEmpty {
                                selectedAgenda(occurrencesByDay: occurrences)
                            }
                        }
                        CalendarSkippedOccurrencesSection(
                            occurrences: skipped) { occurrence in
                                restoreOccurrence(occurrence)
                            }
                        if occurrences.isEmpty && skipped.isEmpty
                            && !dynamicTypeSize.isAccessibilitySize {
                            Text("No scheduled workouts this month")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityIdentifier("calendar.emptyMonth")
                        }
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTabBarClearance.scrollContentBottom)
                    .frame(maxWidth: DashboardLayoutPolicy.centeredMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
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
            .sheet(isPresented: $settingsPresented) {
                NavigationStack { SettingsView() }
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

    @ViewBuilder
    private var calendarTopHeader: some View {
        HStack(alignment: .center, spacing: CadenceTheme.chipGap) {
            Text("Calendar")
                .cadenceFont(.screenTitle)
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Menu {
                scheduleMenuButton("Strength routine", kind: .strength,
                                   systemImage: "dumbbell.fill",
                                   identifier: "calendar.add.strength")
                scheduleMenuButton("Yoga routine", kind: .yoga,
                                   systemImage: "figure.yoga",
                                   identifier: "calendar.add.yoga")
                scheduleMenuButton("Cardio workout", kind: .cardio,
                                   systemImage: "heart.fill",
                                   identifier: "calendar.add.cardio")
            } label: {
                Image(systemName: "plus")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .frame(width: CadenceTheme.circleButtonDiameter,
                           height: CadenceTheme.circleButtonDiameter)
                    .background(CadenceTheme.card, in: Circle())
                    .contentShape(Circle())
            } primaryAction: {
                openSchedule(.strength)
            }
            .cadenceStableMenu()
            .accessibilityLabel(Text("Add workout"))
            .accessibilityIdentifier("calendar.addWorkout")
            CadenceCircleButton(systemImage: "slider.horizontal.3",
                                label: "Settings",
                                accessibilityIdentifier: "calendar.settings") {
                Haptics.selection()
                settingsPresented = true
            }
        }
        .accessibilityIdentifier("calendar.header")
    }

    private func monthHeader(title: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Button {
                changeMonth(month.previous(calendar: calendar))
            } label: {
                Image(systemName: "chevron.left")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Previous month"))
            .accessibilityIdentifier("calendar.previousMonth")

            Spacer(minLength: 0)
            Text(verbatim: title)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("calendar.monthTitle")
            Spacer(minLength: 0)

            Button {
                changeMonth(month.next(calendar: calendar))
            } label: {
                Image(systemName: "chevron.right")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .frame(minWidth: CadenceTheme.hitTarget, minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Next month"))
            .accessibilityIdentifier("calendar.nextMonth")
        }
    }

    private func weekdayHeader(symbols: [String]) -> some View {
        LazyVGrid(columns: gridColumns, spacing: 4) {
            ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
                Text(verbatim: symbol)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private func monthGrid(dates: [Date],
                           occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]]) -> some View {
        LazyVGrid(columns: gridColumns, spacing: 8) {
            ForEach(dates, id: \.self) { date in
                dayCell(date, occurrencesByDay: occurrencesByDay)
            }
        }
    }

    private func dayCell(_ date: Date,
                         occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]]) -> some View {
        let day = calendar.component(.day, from: date)
        let inMonth = month.contains(date, calendar: calendar)
        let dayStart = calendar.startOfDay(for: date)
        let occurrences = (occurrencesByDay[dayStart] ?? []).sorted { $0.date < $1.date }
        let activities = RedesignCalendarPresenter.activities(for: occurrences)
        let isToday = calendar.isDateInToday(date)
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        return Button {
            selectedDate = dayStart
        } label: {
            Text(verbatim: "\(day)")
                .cadenceFont(.bodyMedium)
                .monospacedDigit()
                .lineLimit(1)
                .foregroundStyle(isSelected ? Color.black
                    : (isToday ? CadenceTheme.strength
                        : (inMonth ? CadenceTheme.textPrimary : CadenceTheme.textSecondary)))
                .frame(width: 38, height: 38)
                .background(isSelected ? Color.white : Color.clear, in: Circle())
                .overlay {
                    Circle()
                        .strokeBorder(ringColor(for: activities, inMonth: inMonth),
                                      lineWidth: 2)
                        .opacity(isSelected || activities.isEmpty ? 0 : 1)
                }
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            ForEach(occurrences) { occurrence in
                Button("Edit schedule") {
                    editTarget = CalendarEditTarget(id: occurrence.recordID)
                }
                Button("Reschedule") { rescheduleOccurrence(occurrence) }
            }
        }
        .accessibilityLabel(Text(date.formatted(date: .complete, time: .omitted)))
        .accessibilityValue(Text(activityAccessibilityValue(activities)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("calendar.day.\(Int(dayStart.timeIntervalSince1970))")
        .opacity(inMonth ? 1 : 0.55)
    }

    private func ringColor(for activities: [RedesignCalendarActivity], inMonth: Bool) -> Color {
        guard inMonth, let first = activities.first else { return Color.clear }
        switch first {
        case .strength: return CadenceTheme.strength
        case .cardio: return CadenceTheme.cardio
        case .yoga: return CadenceTheme.yoga
        case .other: return CadenceTheme.textSecondary
        }
    }

    private func activityAccessibilityValue(_ activities: [RedesignCalendarActivity]) -> String {
        activities.map { activity in
            switch activity {
            case .strength: return String(localized: "Strength")
            case .cardio: return String(localized: "Cardio")
            case .yoga: return String(localized: "Yoga")
            case .other: return String(localized: "Workout")
            }
        }.joined(separator: ", ")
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

    func openSchedule(_ kind: CalendarScheduleKind) {
        Haptics.selection()
        scheduleFlow = CalendarScheduleFlow(kind: kind,
                                            initialDate: scheduleMenuDate())
    }

    private func scheduleMenuDate() -> Date {
        if calendar.isDateInToday(selectedDate), month.contains(Date(), calendar: calendar) {
            return ScheduledWorkoutDefaults.defaultDate(calendar: calendar)
        }
        return scheduledDefaultDate(on: selectedDate)
    }
}
