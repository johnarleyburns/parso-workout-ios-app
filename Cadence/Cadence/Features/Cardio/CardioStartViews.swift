import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// All activities list (SPEC §4.8 `AllActivities`): shared by the Cardio start
/// Activity row and the Today All activities sheet.
struct CardioAllActivitiesView: View {
    let selectedType: CardioType
    let onSelect: (CardioType) -> Void
    let onCustom: () -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                HStack {
                    CadenceCircleButton(systemImage: "chevron.down",
                                        label: "Close",
                                        accessibilityIdentifier: "allActivities.close",
                                        action: onClose)
                    Spacer(minLength: 0)
                }
                Text("All activities")
                    .cadenceFont(.screenTitle)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("allActivities.title")
                RedesignGroupedCard {
                    let activities = RedesignCardioStartPresenter.activities
                    ForEach(Array(activities.enumerated()), id: \.element.id) { index, activity in
                        Button {
                            Haptics.selection()
                            switch activity.kind {
                            case .cardio(let type):
                                onSelect(type)
                            case .custom:
                                onCustom()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(verbatim: activity.title)
                                    .cadenceFont(.bodyMedium)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                if case .cardio(let type) = activity.kind,
                                   type == selectedType {
                                    Image(systemName: "checkmark")
                                        .cadenceFont(.captionSemibold)
                                        .foregroundStyle(CadenceTheme.accentText)
                                        .accessibilityHidden(true)
                                }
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
                        .accessibilityIdentifier("allActivities.\(activity.id)")
                        .accessibilityAddTraits(
                            activity.kind == .cardio(selectedType) ? .isSelected : [])
                        if index < activities.count - 1 {
                            Divider().overlay(CadenceTheme.separator)
                        }
                    }
                }
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .accessibilityIdentifier("allActivities.screen")
    }
}

/// Distance goal picker (SPEC §4.8 `CardioGoal`). Preserves the existing
/// presets and custom-distance entry; adds the mockup's 1/5/10 km labels.
struct CardioGoalPickerView: View {
    let type: CardioType
    @Binding var selectedGoalMeters: Double?
    let onClose: () -> Void

    @Environment(AppSettings.self) private var settings
    @State private var customDistance = ""
    @State private var showingCustom: Bool

    init(type: CardioType, selectedGoalMeters: Binding<Double?>, startsWithCustom: Bool = false,
         onClose: @escaping () -> Void) {
        self.type = type
        _selectedGoalMeters = selectedGoalMeters
        self.onClose = onClose
        _showingCustom = State(initialValue: startsWithCustom)
    }

    private var unit: DistanceUnitPreference { settings.distanceUnit }
    private var presets: [CardioGoalPreset] { CardioGoalPreset.all(for: type, unit: unit) }

    private var subtitle: LocalizedStringKey {
        switch type {
        case .run, .walk:
            return "Optional distance to run"
        default:
            return "Optional distance"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    if showingCustom {
                        customDistanceContent
                    } else {
                        goalList
                    }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .navigationTitle("Goal")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: showingCustom ? "chevron.left" : "chevron.down",
                                        label: showingCustom ? "Back" : "Close",
                                        accessibilityIdentifier: "cardioGoal.close") {
                        if showingCustom {
                            showingCustom = false
                        } else {
                            onClose()
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CadenceBottomBar {
                    CadencePrimaryButton(title: "Done", tint: CadenceTheme.accent) {
                        if showingCustom {
                            applyCustom()
                        }
                        onClose()
                    }
                    .accessibilityIdentifier("cardioGoal.done")
                }
            }
        }
        .accessibilityIdentifier("cardioGoal.screen")
    }

    private var goalList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(subtitle)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
            RedesignGroupedCard {
                goalRow(title: LocalizedStringKey("No goal"), meters: nil, id: "noGoal")
                Divider().overlay(CadenceTheme.separator)
                ForEach(Array(presets.enumerated()), id: \.element.id) { index, preset in
                    goalRow(title: LocalizedStringKey(preset.title),
                            meters: preset.meters, id: "\(Int(preset.meters))")
                    Divider().overlay(CadenceTheme.separator)
                    if index == presets.count - 1 {
                        RedesignValueRow(title: "Custom distance",
                                         value: selectedGoalMeters.flatMap { meters in
                                             presets.contains { $0.meters == meters } ? nil
                                             : DistanceFormat.distance(meters, unit: unit)
                                         },
                                         identifier: "cardioGoal.custom") {
                            customDistance = selectedGoalMeters.flatMap { meters -> String? in
                                presets.contains { $0.meters == meters }
                                    ? nil
                                    : String(format: "%.1f", meters / DistanceFormat.unitMeters(unit))
                            } ?? ""
                            showingCustom = true
                        }
                    }
                }
            }
        }
    }

    private func goalRow(title: LocalizedStringKey, meters: Double?, id: String) -> some View {
        Button {
            Haptics.selection()
            selectedGoalMeters = meters
        } label: {
            HStack(spacing: 8) {
                Image(systemName: selectedGoalMeters == meters ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selectedGoalMeters == meters
                                     ? CadenceTheme.accent : CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
                Text(title)
                    .cadenceFont(.bodyMedium)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Spacer(minLength: 8)
            }
            .padding(.horizontal, CadenceTheme.cardInset)
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cardioGoal.\(id)")
        .accessibilityAddTraits(selectedGoalMeters == meters ? .isSelected : [])
    }

    private var customDistanceContent: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            Text("Custom distance")
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            RedesignGroupedCard {
                HStack(spacing: 8) {
                    TextField(unit.abbreviation, text: $customDistance)
                        .keyboardType(.decimalPad)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityIdentifier("cardioGoal.customKm")
                    Text(verbatim: unit.abbreviation)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .frame(minHeight: CadenceTheme.rowMinHeight)
            }
        }
    }

    private func applyCustom() {
        let normalized = customDistance.replacingOccurrences(of: ",", with: ".")
        if let distance = Double(normalized), distance > 0, distance.isFinite {
            selectedGoalMeters = distance * DistanceFormat.unitMeters(unit)
        }
    }
}

/// Optional warm-up / cool-down duration sheet. Off by default; the stored
/// duration is preserved from the existing cardio settings when enabled.
struct CardioPhaseDurationSheet: View {
    let title: LocalizedStringKey
    @Binding var isEnabled: Bool
    @Binding var minutes: Int
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                RedesignGroupedCard {
                    Toggle(isOn: $isEnabled) {
                        Text(title)
                            .cadenceFont(.bodyMedium)
                            .foregroundStyle(CadenceTheme.textPrimary)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .accessibilityIdentifier("cardio.phase.enabled")
                    Divider().overlay(CadenceTheme.separator)
                    Stepper(value: $minutes, in: 1...30) {
                        HStack {
                            Text("Duration")
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 8)
                            Text(verbatim: "\(minutes) min")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .disabled(!isEnabled)
                    .accessibilityIdentifier("cardio.phase.minutes")
                }
                Spacer(minLength: 0)
                CadencePrimaryButton(title: "Done", tint: CadenceTheme.accent) {
                    onClose()
                }
                .accessibilityIdentifier("cardio.phase.done")
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
            .background(CadenceTheme.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.down", label: "Close") {
                        onClose()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Small numeric picker used by the Boxing editor rows.
struct CardioNumberPickerSheet: View {
    let title: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<Int>
    let step: Int
    let formatter: (Int) -> String
    let onClose: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: CadenceTheme.sectionSpacing) {
                RedesignGroupedCard {
                    Stepper(value: $value, in: range, step: step) {
                        HStack {
                            Text(title)
                                .cadenceFont(.bodyMedium)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 8)
                            Text(verbatim: formatter(value))
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                }
                Spacer(minLength: 0)
                CadencePrimaryButton(title: "Done", tint: CadenceTheme.accent) {
                    onClose()
                }
                .accessibilityIdentifier("boxing.picker.done")
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
            .background(CadenceTheme.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceCircleButton(systemImage: "chevron.down", label: "Close") {
                        onClose()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
