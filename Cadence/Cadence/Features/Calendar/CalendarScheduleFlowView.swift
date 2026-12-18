import SwiftUI
import CadenceCore
import CadencePhoneFeatures

enum CalendarScheduleKind: String, Identifiable {
    case strength
    case yoga
    case cardio

    var id: String { rawValue }

    var title: String {
        switch self {
        case .strength: return String(localized: "Strength routine")
        case .yoga: return String(localized: "Yoga routine")
        case .cardio: return String(localized: "Cardio workout")
        }
    }
}

/// Reuses the production routine/cardio selection and creation screens in
/// schedule-only mode: the shared Schedule checkbox is forced on and no Start
/// action is offered. Saving the Schedule button finishes here, dismisses the
/// flow, and lands on the Calendar tab.
struct CalendarScheduleFlowView: View {
    let kind: CalendarScheduleKind
    let initialDate: Date
    let onFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSelection) private var rootTabSelection

    var body: some View {
        NavigationStack {
            Group {
                switch kind {
                case .strength:
                    CalendarStrengthPickerView(initialDate: initialDate,
                                               scheduleOnly: true,
                                               onFinished: finish)
                case .yoga:
                    CalendarYogaPickerView(initialDate: initialDate,
                                           scheduleOnly: true,
                                           onFinished: finish)
                case .cardio:
                    CalendarCardioPickerView(initialDate: initialDate,
                                             scheduleOnly: true,
                                             onFinished: finish)
                }
            }
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") {
                        dismiss()
                    }
                    .accessibilityIdentifier("calendar.flow.cancel")
                }
            }
        }
        .accessibilityIdentifier("calendar.flow")
    }

    private func finish() {
        rootTabSelection.wrappedValue = .calendar
        onFinished()
    }
}
