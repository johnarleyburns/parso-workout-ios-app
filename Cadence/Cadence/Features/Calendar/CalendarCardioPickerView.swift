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
    var onSelectChoice: ((RedesignScheduleChoice) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var selectedType: WorkoutType?

    var body: some View {
        List {
            Section {
                ForEach(WorkoutType.selectableCardio) { type in
                    Button {
                        if let onSelectChoice, let cardioType = type.cardioType,
                           let choice = RedesignSchedulePresenter.cardioChoice(
                            type: cardioType,
                            title: RedesignCardioStartPresenter.activityTitle(for: cardioType)) {
                            Haptics.selection()
                            onSelectChoice(choice)
                            dismiss()
                        } else {
                            selectedType = type
                        }
                    } label: {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Image(systemName: type.symbol)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.accentText)
                                .frame(width: CadenceTheme.rowIconColumn)
                                .accessibilityHidden(true)
                            Text(type.displayName)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 0)
                            if selectedType == type {
                                Image(systemName: "checkmark")
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.accentText)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight,
                               alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selectedType == type ? .isSelected : [])
                    .accessibilityIdentifier("calendar.cardio.\(type.rawValue)")
                }
                NavigationLink {
                    OtherCardioEntryView(
                        onStart: { _, _, _, _ in },
                        scheduleOnly: scheduleOnly,
                        initialScheduleDate: initialDate,
                        onScheduled: onFinished)
                } label: {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: WorkoutType.other.symbol)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        Text(WorkoutType.other.displayName)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
                .accessibilityIdentifier("calendar.cardio.other")
            }
        }
        .listStyle(.insetGrouped)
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
        } else if type == .hiit {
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
