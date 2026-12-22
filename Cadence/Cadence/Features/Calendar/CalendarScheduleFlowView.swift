import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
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

/// Single-screen Schedule flow (SPEC §4.10 `Schedule`): segmented
/// Strength/Yoga/Cardio, Routine, Date, Repeat and Add to calendar. The
/// existing routine/cardio pickers are reused in a sheet so every creation and
/// edit path stays available.
struct CalendarScheduleFlowView: View {
    let kind: CalendarScheduleKind
    let initialDate: Date
    let onFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootTabSelection) private var rootTabSelection
    @State private var selectedKind: CalendarScheduleKind
    @State private var selection: RedesignScheduleChoice?
    @State private var showingPicker = false

    init(kind: CalendarScheduleKind, initialDate: Date,
         onFinished: @escaping () -> Void) {
        self.kind = kind
        self.initialDate = initialDate
        self.onFinished = onFinished
        _selectedKind = State(initialValue: kind)
    }

    var body: some View {
        NavigationStack {
            CadenceAdaptivePage { _ in
                ScrollView {
                    VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                        Picker("Activity", selection: $selectedKind) {
                            ForEach(CalendarScheduleKind.allCases) { kind in
                                Text(LocalizedStringKey(kind.segmentTitle)).tag(kind)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("calendar.flow.kind")

                        routineCard

                        if let selection {
                            ScheduleWorkoutSection(
                                title: selection.title,
                                payloadData: selection.payloadData,
                                payloadVersion: selection.payloadVersion,
                                defaultDurationMinutes: selection.defaultDurationMinutes,
                                hasDurationEstimate: selection.hasDurationEstimate,
                                initialDate: initialDate,
                                forcedOn: true,
                                dateBeforeRepeat: true,
                                onSaved: finish,
                                showsCheckbox: false)
                                .padding(CadenceTheme.cardInset)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    CadenceTheme.card,
                                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                         style: .continuous))
                                .accessibilityIdentifier("calendar.flow.schedule")
                        }
                    }
                    .padding(.top, CadenceTheme.pageTopInset)
                    .padding(.bottom, CadenceTheme.pageBottomInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .navigationTitle("Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.down",
                                        label: "Close",
                                        accessibilityIdentifier: "calendar.flow.cancel") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $showingPicker) {
                NavigationStack {
                    schedulePicker
                        .navigationTitle(selectedKind.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                CadenceToolbarIconButton(systemImage: "xmark",
                                                         label: "Cancel") {
                                    showingPicker = false
                                }
                            }
                        }
                }
            }
        }
        .onChange(of: selectedKind) { _, _ in
            selection = nil
        }
        .accessibilityIdentifier("calendar.flow")
    }

    private var routineCard: some View {
        Button {
            showingPicker = true
        } label: {
            HStack(spacing: 8) {
                Text("Routine")
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
                Text(verbatim: selection?.title ?? String(localized: "Choose routine"))
                    .cadenceFont(.body)
                    .foregroundStyle(selection == nil
                                     ? CadenceTheme.textSecondary : CadenceTheme.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(
            CadenceTheme.card,
            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                 style: .continuous))
        .accessibilityIdentifier("calendar.flow.routine")
    }

    @ViewBuilder
    private var schedulePicker: some View {
        switch selectedKind {
        case .strength:
            CalendarStrengthPickerView(initialDate: initialDate,
                                       scheduleOnly: true,
                                       onFinished: finish,
                                       onSelectChoice: choose)
        case .yoga:
            CalendarYogaPickerView(initialDate: initialDate,
                                   scheduleOnly: true,
                                   onFinished: finish,
                                   onSelectChoice: choose)
        case .cardio:
            CalendarCardioPickerView(initialDate: initialDate,
                                     scheduleOnly: true,
                                     onFinished: finish,
                                     onSelectChoice: choose)
        }
    }

    private func choose(_ choice: RedesignScheduleChoice) {
        selection = choice
        showingPicker = false
    }

    private func finish() {
        rootTabSelection.wrappedValue = .calendar
        onFinished()
    }
}
