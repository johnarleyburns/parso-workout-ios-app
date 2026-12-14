import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Existing cardio plan setup screens plus Other Cardio, reused in schedule-
/// only mode from the Calendar flow. Every setup screen hides Start and shows
/// the forced Schedule section with its final Schedule button.
struct CalendarCardioPickerView: View {
    let initialDate: Date
    var scheduleOnly: Bool = true
    let onFinished: () -> Void

    @State private var selectedType: WorkoutType?

    var body: some View {
        List {
            ForEach(WorkoutType.selectableCardio) { type in
                Button {
                    selectedType = type
                } label: {
                    Label(type.displayName, systemImage: type.symbol)
                        .frame(minHeight: 44)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("calendar.cardio.\(type.rawValue)")
            }
            NavigationLink {
                OtherCardioEntryView(
                    onStart: { _, _, _, _ in },
                    scheduleOnly: scheduleOnly,
                    initialScheduleDate: initialDate,
                    onScheduled: onFinished)
            } label: {
                Label(WorkoutType.other.displayName, systemImage: WorkoutType.other.symbol)
                    .frame(minHeight: 44)
            }
            .accessibilityIdentifier("calendar.cardio.other")
        }
        .accessibilityIdentifier("calendar.cardio.picker")
        .sheet(item: $selectedType) { type in
            cardioSetup(for: type)
        }
    }

    private func finishSheet() {
        selectedType = nil
        onFinished()
    }

    @ViewBuilder
    private func cardioSetup(for type: WorkoutType) -> some View {
        if type.usesGPS, let cardioType = type.cardioType {
            CardioGoalSheet(type: cardioType,
                            scheduleOnly: scheduleOnly,
                            initialScheduleDate: initialDate,
                            onScheduled: finishSheet) { _, _, _, _ in }
        } else if type == .hiit || type == .boxing {
            IntervalSetupView(type: type,
                              scheduleOnly: scheduleOnly,
                              initialScheduleDate: initialDate,
                              onScheduled: finishSheet) { _ in }
        } else {
            TimerCardioSetupView(type: type.cardioType ?? .other,
                                 scheduleOnly: scheduleOnly,
                                 initialScheduleDate: initialDate,
                                 onScheduled: finishSheet,
                                 onSaved: { _ in })
        }
    }
}
