import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Identifies one occurrence to move without changing the rest of its
/// repeating schedule rule.
struct OccurrenceRescheduleTarget: Identifiable {
    let id = UUID()
    let recordID: UUID
    let occurrenceDayKey: String
    let title: String
    let scheduledDate: Date
}

/// Per-occurrence reschedule sheet shared by Today and Calendar. Saving writes
/// only the occurrence override keyed by the original local day key.
struct OccurrenceRescheduleView: View {
    let target: OccurrenceRescheduleTarget
    let onFinished: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDate: Date
    @State private var saveError: String?

    init(target: OccurrenceRescheduleTarget, onFinished: @escaping () -> Void) {
        self.target = target
        self.onFinished = onFinished
        _selectedDate = State(initialValue: target.scheduledDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(target.title)
                        .font(CadenceType.bodySemibold)
                    Text("Only this occurrence moves. The rest of your schedule stays the same.")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                }
                Section {
                    DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                        .accessibilityIdentifier("occurrenceReschedule.date")
                    DatePicker("Time", selection: $selectedDate,
                               displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("occurrenceReschedule.time")
                }
                if let saveError {
                    Section {
                        Text(saveError)
                            .font(CadenceType.caption)
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("occurrenceReschedule.error")
                    }
                }
            }
            .navigationTitle("Reschedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") {
                        dismiss()
                        onFinished()
                    }
                    .accessibilityIdentifier("occurrenceReschedule.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") {
                        save()
                    }
                    .accessibilityIdentifier("occurrenceReschedule.save")
                }
            }
        }
        .accessibilityIdentifier("occurrenceReschedule")
    }

    private func save() {
        do {
            guard try ScheduledWorkoutStore.rescheduleOccurrence(
                recordID: target.recordID,
                occurrenceDayKey: target.occurrenceDayKey,
                to: selectedDate,
                in: context) else {
                saveError = String(localized: "This scheduled workout could not be updated.")
                return
            }
            NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                            object: target.recordID)
            Haptics.selection()
            dismiss()
            onFinished()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
