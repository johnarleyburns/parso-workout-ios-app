import SwiftUI
import CadenceCore
import CadencePhoneFeatures

enum CalendarScheduleKind: String, Identifiable, CaseIterable {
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

    var segmentTitle: String {
        switch self {
        case .strength: return String(localized: "Strength")
        case .yoga: return String(localized: "Yoga")
        case .cardio: return String(localized: "Cardio")
        }
    }
}

/// Reuses the production routine/cardio selection and creation screens in
/// schedule-only mode (SPEC §4.10 `Schedule`): segmented Strength/Yoga/Cardio
/// at the top, the existing routine picker beneath, and the existing
/// Date/Repeat/Schedule section on the chosen routine's detail page. Saving
/// finishes here, dismisses the flow, and lands on the Calendar tab.
struct CalendarScheduleFlowView: View {
    let kind: CalendarScheduleKind
    let initialDate: Date
    let onFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSelection) private var rootTabSelection
    @State private var selectedKind: CalendarScheduleKind

    init(kind: CalendarScheduleKind, initialDate: Date,
         onFinished: @escaping () -> Void) {
        self.kind = kind
        self.initialDate = initialDate
        self.onFinished = onFinished
        _selectedKind = State(initialValue: kind)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Activity", selection: $selectedKind) {
                    ForEach(CalendarScheduleKind.allCases) { kind in
                        Text(LocalizedStringKey(kind.segmentTitle)).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .accessibilityIdentifier("calendar.flow.kind")

                Group {
                    switch selectedKind {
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
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Schedule")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.down",
                                        label: "Close",
                                        accessibilityIdentifier: "calendar.flow.cancel") {
                        dismiss()
                    }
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
