import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Edits an existing scheduled workout from the Calendar: the full workout
/// (strength exercises/sets, cardio type, or yoga poses/holds) plus name and
/// schedule controls. The Schedule checkbox is forced on, and Remove
/// soft-cancels the record without erasing it from the store or backups.
struct CalendarEditScheduleView: View {
    let recordID: UUID
    let title: String
    let payloadData: Data
    let payloadVersion: Int
    let scheduledDate: Date
    let durationMinutes: Int
    let repeatWeekdays: Set<Int>
    let timeZoneIdentifier: String
    let repeatEndDayKey: String
    let onFinished: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var model: CalendarEditableWorkout
    @State private var loadFailed: Bool
    @State private var yogaCatalog: YogaCatalog?
    @State private var confirmRemove = false
    @State private var removeError: String?

    init(recordID: UUID, title: String, payloadData: Data, payloadVersion: Int,
         scheduledDate: Date, durationMinutes: Int, repeatWeekdays: Set<Int>,
         timeZoneIdentifier: String = "", repeatEndDayKey: String = "",
         onFinished: @escaping () -> Void) {
        self.recordID = recordID
        self.title = title
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.scheduledDate = scheduledDate
        self.durationMinutes = durationMinutes
        self.repeatWeekdays = repeatWeekdays
        self.timeZoneIdentifier = timeZoneIdentifier
        self.repeatEndDayKey = repeatEndDayKey
        self.onFinished = onFinished
        let decoded = try? CalendarEditableWorkout(title: title,
                                                   payloadData: payloadData,
                                                   payloadVersion: payloadVersion)
        _loadFailed = State(initialValue: decoded == nil)
        _model = State(initialValue: decoded ?? CalendarEditableWorkout(
            title: title, content: .cardio(type: .other)))
    }

    private var draftTitle: String {
        if loadFailed { return title }
        let trimmed = model.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? String(localized: "Workout") : trimmed
    }

    private var draftPayloadData: Data {
        if loadFailed { return payloadData }
        return model.payloadData ?? payloadData
    }

    var body: some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        if loadFailed {
                            Text("This workout could not be read.")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .accessibilityIdentifier("calendar.edit.unavailable")
                        } else {
                            workoutSection
                        }

                        ScheduleWorkoutSection(
                            title: draftTitle,
                            payloadData: draftPayloadData,
                            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                            defaultDurationMinutes: durationMinutes,
                            initialDate: scheduledDate,
                            existingRecordID: recordID,
                            existingDurationMinutes: durationMinutes,
                            existingRepeatWeekdays: repeatWeekdays,
                            existingRepeatEndDayKey: repeatEndDayKey,
                            existingTimeZoneIdentifier: timeZoneIdentifier,
                            forcedOn: true,
                            dateBeforeRepeat: true,
                            onSaved: {
                                dismiss()
                                onFinished()
                            })

                        Divider()

                        Button(role: .destructive) {
                            confirmRemove = true
                        } label: {
                            Label("Remove schedule", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadenceSecondaryButtonStyle(tint: CadenceTheme.destructive))
                        .accessibilityIdentifier("calendar.edit.remove")

                        if let removeError {
                            Text(removeError)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.destructive)
                        }
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                    .frame(maxWidth: DashboardLayoutPolicy.centeredMaxWidth,
                           alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .navigationTitle("Edit schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") {
                        dismiss()
                        onFinished()
                    }
                    .accessibilityIdentifier("calendar.edit.cancel")
                }
            }
            .alert("Remove this schedule?", isPresented: $confirmRemove) {
                Button("Remove", role: .destructive) { remove() }
                    .accessibilityIdentifier("calendar.edit.confirmRemove")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the scheduled workout from your calendar. It stays in your saved records.")
            }
            .task {
                if case .yoga = model.content, yogaCatalog == nil {
                    yogaCatalog = try? await YogaCatalogCache.shared.catalog()
                }
            }
        }
        .accessibilityIdentifier("calendar.edit")
    }

    @ViewBuilder
    private var workoutSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Workout")
            TextField("Workout name", text: $model.title)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("calendar.edit.name")
            CalendarWorkoutContentEditor(model: $model, yogaCatalog: yogaCatalog)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("calendar.edit.workout")
    }

    private func remove() {
        do {
            _ = try ScheduledWorkoutStore.cancel(recordID: recordID, in: context)
            NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: recordID)
            removeError = nil
            dismiss()
            onFinished()
        } catch {
            removeError = error.localizedDescription
        }
    }
}
