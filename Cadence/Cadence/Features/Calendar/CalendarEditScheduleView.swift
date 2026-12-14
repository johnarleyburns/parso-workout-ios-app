import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Edits an existing scheduled workout from the Calendar. The Schedule
/// checkbox is forced on (calendar path), and Remove soft-cancels the record
/// after confirmation without erasing it from the store or backups.
struct CalendarEditScheduleView: View {
    let recordID: UUID
    let title: String
    let payloadData: Data
    let payloadVersion: Int
    let scheduledDate: Date
    let durationMinutes: Int
    let repeatWeekdays: Set<Int>
    let onFinished: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmRemove = false
    @State private var removeError: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScheduleWorkoutSection(
                        title: title,
                        payloadData: payloadData,
                        payloadVersion: payloadVersion,
                        defaultDurationMinutes: durationMinutes,
                        initialDate: scheduledDate,
                        existingRecordID: recordID,
                        existingDurationMinutes: durationMinutes,
                        existingRepeatWeekdays: repeatWeekdays,
                        forcedOn: true,
                        onSaved: {
                            dismiss()
                            onFinished()
                        })
                    .padding(CGFloat(LayoutMetrics.pagePadding))
                    .background(.background.secondary,
                                in: RoundedRectangle(cornerRadius: CGFloat(LayoutMetrics.cardCornerRadius)))

                    Button(role: .destructive) {
                        confirmRemove = true
                    } label: {
                        Label("Remove schedule", systemImage: "trash")
                            .font(CadenceType.bodySemibold)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("calendar.edit.remove")

                    if let removeError {
                        Text(removeError)
                            .font(CadenceType.caption)
                            .foregroundStyle(.red)
                    }
                }
                .padding(CGFloat(LayoutMetrics.pagePadding))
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
        }
        .accessibilityIdentifier("calendar.edit")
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
