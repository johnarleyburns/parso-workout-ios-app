import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Shared expanding schedule section used by every routine/plan/cardio setup
/// surface and by the Calendar add/edit flows. In Calendar's add flow
/// `forcedOn` keeps the checkbox checked and disabled, so the caller can omit
/// its Start action.
struct ScheduleWorkoutSection: View {
    let title: String
    let payloadData: Data
    let payloadVersion: Int
    let defaultDurationMinutes: Int
    var hasDurationEstimate: Bool = false
    var initialDate: Date? = nil
    var existingRecordID: UUID? = nil
    var existingDurationMinutes: Int? = nil
    var existingRepeatWeekdays: Set<Int> = []
    var existingRepeatEndDayKey: String = ""
    var existingTimeZoneIdentifier: String = ""
    var forcedOn: Bool = false
    var dateBeforeRepeat: Bool = false
    var isSaveDisabled: Bool = false
    var beforeSave: (() -> Bool)? = nil
    var onSaved: (() -> Void)? = nil
    var showsCheckbox: Bool = true

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded: Bool
    @State private var isRepeating: Bool
    @State private var repeatDays: Set<Int>
    @State private var selectedDate: Date
    @State private var hasRepeatEndDate: Bool
    @State private var repeatEndDate: Date
    @State private var durationMinutes: Int
    @State private var minutesText: String
    @State private var durationChoice: ScheduledWorkoutDefaults.DurationChoice
    @State private var hasEditedDuration: Bool
    @State private var hasExpandedOnce: Bool
    @State private var saveError: String?
    @State private var savedMessage = false

    init(title: String,
         payloadData: Data,
         payloadVersion: Int,
         defaultDurationMinutes: Int,
         hasDurationEstimate: Bool = false,
         initialDate: Date? = nil,
         existingRecordID: UUID? = nil,
         existingDurationMinutes: Int? = nil,
         existingRepeatWeekdays: Set<Int> = [],
         existingRepeatEndDayKey: String = "",
         existingTimeZoneIdentifier: String = "",
         forcedOn: Bool = false,
         dateBeforeRepeat: Bool = false,
         isSaveDisabled: Bool = false,
         beforeSave: (() -> Bool)? = nil,
         onSaved: (() -> Void)? = nil,
         showsCheckbox: Bool = true) {
        self.title = title
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.defaultDurationMinutes = defaultDurationMinutes
        self.hasDurationEstimate = hasDurationEstimate
        self.initialDate = initialDate
        self.existingRecordID = existingRecordID
        self.existingDurationMinutes = existingDurationMinutes
        self.existingRepeatWeekdays = existingRepeatWeekdays
        self.existingRepeatEndDayKey = existingRepeatEndDayKey
        self.existingTimeZoneIdentifier = existingTimeZoneIdentifier
        self.forcedOn = forcedOn
        self.dateBeforeRepeat = dateBeforeRepeat
        self.isSaveDisabled = isSaveDisabled
        self.beforeSave = beforeSave
        self.onSaved = onSaved
        self.showsCheckbox = showsCheckbox

        let start = initialDate ?? ScheduledWorkoutDefaults.defaultDate()
        let estimate = hasDurationEstimate ? defaultDurationMinutes : nil
        let duration = max(1, existingDurationMinutes
            ?? ScheduledWorkoutDefaults.minutes(estimate: estimate))
        let weekdays = existingRepeatWeekdays
        let parsedEnd = existingRepeatEndDayKey.isEmpty ? nil
            : ScheduleDayKey.date(from: existingRepeatEndDayKey)
        let defaultEnd = ScheduledWorkoutDefaults.defaultRepeatEndDate(from: start)
        _isExpanded = State(initialValue: forcedOn || existingRecordID != nil)
        _isRepeating = State(initialValue: !weekdays.isEmpty)
        _repeatDays = State(initialValue: weekdays)
        _selectedDate = State(initialValue: start)
        _hasRepeatEndDate = State(initialValue: !existingRepeatEndDayKey.isEmpty)
        _repeatEndDate = State(initialValue: max(parsedEnd ?? defaultEnd, start))
        _durationMinutes = State(initialValue: duration)
        _minutesText = State(initialValue: "\(duration)")
        _durationChoice = State(initialValue: ScheduledWorkoutDefaults.durationChoice(
            estimate: estimate, existingMinutes: existingDurationMinutes))
        _hasEditedDuration = State(initialValue: existingDurationMinutes != nil)
        _hasExpandedOnce = State(initialValue: forcedOn || existingRecordID != nil)
    }

    private var canSave: Bool {
        guard !isSaveDisabled else { return false }
        if isRepeating && repeatDays.isEmpty { return false }
        if isRepeating && hasRepeatEndDate
            && ScheduleDayKey.format(repeatEndDate) < ScheduleDayKey.format(selectedDate) {
            return false
        }
        return ScheduledWorkoutDefaults.minutes(fromText: minutesText) != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if showsCheckbox {
                checkboxButton(
                    label: String(localized: "Schedule this workout"),
                    isOn: isExpanded,
                    disabled: false,
                    identifier: "schedule.checkbox") {
                    guard !forcedOn else { return }
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                        if !isExpanded {
                            if !hasExpandedOnce {
                                selectedDate = ScheduledWorkoutDefaults.defaultDate()
                                hasExpandedOnce = true
                            }
                            if !isRepeating && repeatDays.isEmpty {
                                repeatDays = [ScheduleWeekday.isoWeekday(for: selectedDate)]
                            }
                        }
                        isExpanded.toggle()
                    }
                }
                .disabled(forcedOn)
            }

            if isExpanded {
                if dateBeforeRepeat {
                    dateAndTimeControls
                    repeatingControls
                } else {
                    repeatingControls
                    dateAndTimeControls
                }
                durationControls
                if let saveError {
                    Text(saveError)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.destructive)
                        .accessibilityIdentifier("schedule.error")
                }
                if savedMessage {
                    Label("Scheduled", systemImage: "checkmark.circle.fill")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.success)
                        .accessibilityIdentifier("schedule.saved")
                }
                Button {
                    save()
                } label: {
                    Label(saveButtonTitle, systemImage: "calendar.badge.plus")
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .disabled(!canSave)
                .accessibilityIdentifier("schedule.save")
            }
        }
        .padding(.vertical, 4)
        .onChange(of: defaultDurationMinutes) { _, newValue in
            guard !hasEditedDuration else { return }
            let estimate = hasDurationEstimate ? newValue : nil
            durationChoice = ScheduledWorkoutDefaults.durationChoice(estimate: estimate)
            let minutes = ScheduledWorkoutDefaults.minutes(estimate: estimate)
            durationMinutes = minutes
            minutesText = "\(minutes)"
        }
        .onChange(of: selectedDate) { _, newValue in
            if hasRepeatEndDate && ScheduleDayKey.format(repeatEndDate)
                < ScheduleDayKey.format(newValue) {
                repeatEndDate = newValue
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("schedule.section")
    }

    private var repeatingControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            checkboxButton(
                label: String(localized: "Repeating"),
                isOn: isRepeating,
                disabled: false,
                identifier: "schedule.repeating") {
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                    isRepeating.toggle()
                    if isRepeating && repeatDays.isEmpty {
                        repeatDays = [ScheduleWeekday.isoWeekday(for: selectedDate)]
                    }
                }
            }

            if isRepeating {
                Text("Repeat on")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(1...7, id: \.self) { iso in
                            ScheduleWeekdayCheckbox(
                                iso: iso,
                                isSelected: repeatDays.contains(iso)) {
                                if repeatDays.contains(iso) {
                                    repeatDays.remove(iso)
                                } else {
                                    repeatDays.insert(iso)
                                }
                            }
                        }
                    }
                }
                .accessibilityIdentifier("schedule.weekdays")

                checkboxButton(
                    label: String(localized: "Ends on"),
                    isOn: hasRepeatEndDate,
                    disabled: false,
                    identifier: "schedule.repeatEnd") {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                        hasRepeatEndDate.toggle()
                        if hasRepeatEndDate
                            && ScheduleDayKey.format(repeatEndDate)
                                < ScheduleDayKey.format(selectedDate) {
                            repeatEndDate = selectedDate
                        }
                    }
                }
                if hasRepeatEndDate {
                    DatePicker("Ends on", selection: $repeatEndDate,
                               in: Calendar.current.startOfDay(for: selectedDate)...Date.distantFuture,
                               displayedComponents: .date)
                        .labelsHidden()
                        .accessibilityLabel(Text("Ends on"))
                        .accessibilityIdentifier("schedule.repeatEndDate")
                }
            }
        }
    }

    private var dateAndTimeControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                .accessibilityIdentifier("schedule.date")
            DatePicker("Time", selection: $selectedDate, displayedComponents: .hourAndMinute)
                .accessibilityIdentifier("schedule.time")
        }
    }

    private var durationControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Duration")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                ForEach(ScheduledWorkoutDefaults.presetMinutes, id: \.self) { minutes in
                    durationPill(title: "\(minutes) min",
                                 selected: durationChoice == .preset(minutes),
                                 identifier: "schedule.duration.\(minutes)") {
                        hasEditedDuration = true
                        durationChoice = .preset(minutes)
                        durationMinutes = minutes
                        minutesText = "\(minutes)"
                    }
                }
                durationPill(title: "Custom",
                             selected: durationChoice == .custom,
                             identifier: "schedule.duration.custom") {
                    hasEditedDuration = true
                    durationChoice = .custom
                }
            }
            HStack(spacing: 8) {
                Text(durationChoice == .custom
                     ? LocalizedStringKey("Custom minutes")
                     : LocalizedStringKey("Minutes"))
                    .cadenceFont(.caption)
                    .foregroundStyle(durationChoice == .custom
                                     ? CadenceTheme.accentText : CadenceTheme.textSecondary)
                TextField("Minutes", text: $minutesText)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 120)
                    .overlay {
                        if durationChoice == .custom {
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(CadenceTheme.accent, lineWidth: 1.5)
                                .allowsHitTesting(false)
                        }
                    }
                    .accessibilityLabel(durationChoice == .custom
                                        ? Text("Custom minutes") : Text("Minutes"))
                    .accessibilityIdentifier("schedule.minutes")
                    .onChange(of: minutesText) { _, newValue in
                        if let parsed = ScheduledWorkoutDefaults.minutes(fromText: newValue) {
                            if parsed != durationMinutes {
                                hasEditedDuration = true
                                durationChoice = ScheduledWorkoutDefaults.presetMinutes.contains(parsed)
                                    ? .preset(parsed) : .custom
                            }
                            durationMinutes = parsed
                        } else if newValue != "\(durationMinutes)" {
                            hasEditedDuration = true
                            durationChoice = .custom
                        }
                    }
            }
        }
    }

    private var saveButtonTitle: LocalizedStringKey {
        forcedOn && existingRecordID == nil
            ? LocalizedStringKey("Add to calendar")
            : LocalizedStringKey("Schedule")
    }

    private func save() {
        guard canSave else { return }
        guard !isRepeating || !repeatDays.isEmpty else { return }
        guard let duration = ScheduledWorkoutDefaults.minutes(fromText: minutesText) else { return }
        if let beforeSave, !beforeSave() { return }
        let timeZoneIdentifier = existingTimeZoneIdentifier.isEmpty
            ? TimeZone.current.identifier : existingTimeZoneIdentifier
        let endDayKey = isRepeating && hasRepeatEndDate
            ? ScheduleDayKey.format(repeatEndDate) : ""
        let draft = ScheduledWorkoutDraft(
            title: title,
            payloadData: payloadData,
            payloadVersion: payloadVersion,
            scheduledDate: selectedDate,
            durationMinutes: duration,
            repeatWeekdays: isRepeating ? repeatDays : [],
            timeZoneIdentifier: timeZoneIdentifier,
            repeatEndDayKey: endDayKey)
        do {
            if let existingRecordID {
                guard try ScheduledWorkoutStore.update(recordID: existingRecordID,
                                                       with: draft, in: context) else {
                    saveError = String(localized: "This scheduled workout could not be updated.")
                    return
                }
                NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                                object: existingRecordID)
            } else {
                let row = try ScheduledWorkoutStore.create(draft, in: context)
                NotificationCenter.default.post(name: .scheduledWorkoutCreated,
                                                object: row.id)
            }
            saveError = nil
            savedMessage = true
            Haptics.prAchieved()
            onSaved?()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
