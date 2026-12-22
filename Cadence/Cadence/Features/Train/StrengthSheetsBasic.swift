import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Shared dark sheet chrome for the redesign sheets: 32 pt top radius, 38 x 5
/// grabber, optional title, and canvas background.
struct StrengthSheetChrome<Content: View>: View {
    var title: String? = nil
    let content: () -> Content

    init(title: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule()
                .fill(CadenceTheme.elevated)
                .frame(width: CadenceTheme.sheetGrabberWidth,
                       height: CadenceTheme.sheetGrabberHeight)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .accessibilityHidden(true)
            if let title {
                Text(verbatim: title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityAddTraits(.isHeader)
            }
            content()
        }
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .padding(.bottom, CadenceTheme.pageBottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(CadenceTheme.background.ignoresSafeArea())
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(CadenceTheme.sheetTopRadius)
    }
}

/// Numeric keypad sheet with Weight/Reps toggle (SPEC §4.6 `Edit`).
struct StrengthKeypadSheet: View {
    let exerciseName: String
    let setNumber: Int
    let unit: MeasurementUnitPreference
    let initialMode: StrengthKeypadMode
    let initialWeightText: String
    let initialReps: Int
    let onApplyWeight: (Double) -> Void
    let onApplyReps: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var model: StrengthKeypadModel
    @State private var weightEntry: String
    @State private var repsEntry: String

    init(exerciseName: String, setNumber: Int, unit: MeasurementUnitPreference,
         initialMode: StrengthKeypadMode, initialWeightText: String, initialReps: Int,
         onApplyWeight: @escaping (Double) -> Void,
         onApplyReps: @escaping (Int) -> Void) {
        self.exerciseName = exerciseName
        self.setNumber = setNumber
        self.unit = unit
        self.initialMode = initialMode
        self.initialWeightText = initialWeightText
        self.initialReps = initialReps
        self.onApplyWeight = onApplyWeight
        self.onApplyReps = onApplyReps
        _weightEntry = State(initialValue: initialWeightText)
        _repsEntry = State(initialValue: "\(initialReps)")
        _model = State(initialValue: StrengthKeypadModel(
            mode: initialMode,
            entry: initialMode == .weight ? initialWeightText : "\(initialReps)"))
    }

    private var keys: [String] {
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
    }

    private var currentValueText: String {
        model.entry.isEmpty ? "0" : model.entry
    }

    private var canApplyCurrent: Bool {
        switch model.mode {
        case .weight: return model.weightValue != nil
        case .reps: return model.repsValue != nil
        }
    }

    var body: some View {
        StrengthSheetChrome {
            VStack(spacing: 16) {
                Text("\(exerciseName) · Set \(max(1, setNumber))")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Picker("Value", selection: Binding(
                    get: { model.mode },
                    set: { newMode in switchMode(to: newMode) })) {
                        Text("Weight").tag(StrengthKeypadMode.weight)
                        Text("Reps").tag(StrengthKeypadMode.reps)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("strength.keypad.mode")
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    CadenceMetricText(text: currentValueText, weight: .heavy)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityIdentifier("strength.keypad.value")
                    if model.mode == .weight {
                        Text(verbatim: unit.abbreviation)
                            .cadenceFont(.title)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                .padding(.vertical, 4)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                          spacing: 10) {
                    ForEach(keys, id: \.self) { key in
                        keyButton(key)
                    }
                }
                Spacer(minLength: 0)
                Button {
                    applyAndDismiss()
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: CadenceTheme.strength,
                    minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .disabled(!canApplyCurrent)
                .accessibilityIdentifier("strength.keypad.done")
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityIdentifier("strength.keypad.sheet")
    }

    private func keyButton(_ key: String) -> some View {
        Button {
            if key == "." && model.mode == .reps { return }
            model.tap(key)
            saveCurrentEntry()
        } label: {
            Group {
                if key == "⌫" {
                    Image(systemName: "delete.left")
                        .cadenceFont(.title)
                } else {
                    Text(verbatim: key)
                        .cadenceFont(.title)
                }
            }
            .foregroundStyle(CadenceTheme.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(key == "." && model.mode == .reps ? 0.25 : 1)
        .accessibilityLabel(key == "⌫" ? Text("Delete") : Text(verbatim: key))
        .accessibilityIdentifier(key == "⌫" ? "strength.keypad.back" : "strength.keypad.\(key)")
    }

    private func switchMode(to newMode: StrengthKeypadMode) {
        saveCurrentEntry()
        model.switchMode(newMode)
        model.setEntry(newMode == .weight ? weightEntry : repsEntry)
    }

    private func saveCurrentEntry() {
        if model.mode == .weight {
            weightEntry = model.entry
        } else {
            repsEntry = model.entry
        }
    }

    private func applyAndDismiss() {
        saveCurrentEntry()
        let weightModel = StrengthKeypadModel(mode: .weight, entry: weightEntry)
        if let weight = weightModel.weightValue { onApplyWeight(weight) }
        let repsModel = StrengthKeypadModel(mode: .reps, entry: repsEntry)
        if let reps = repsModel.repsValue { onApplyReps(reps) }
        dismiss()
    }
}

/// Last time sheet: previous session sets with a Use action (SPEC §4.6 `Last`).
struct StrengthLastTimeSheet: View {
    let exerciseName: String
    let sets: [SessionRenderModel.SetDisplay]
    let unit: MeasurementUnitPreference
    let onUse: (SessionRenderModel.SetDisplay) -> Void

    @Environment(\.dismiss) private var dismiss

    private var useLine: String? {
        guard let first = sets.first else { return nil }
        return SessionRenderModel.setLineText(first, unit: unit)
            .replacingOccurrences(of: " \(unit.abbreviation)", with: "")
    }

    var body: some View {
        StrengthSheetChrome(title: String(localized: "Last time")) {
            if sets.isEmpty {
                VStack(spacing: 12) {
                    Text("No previous history")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    Button {
                        dismiss()
                    } label: {
                        Text("Done").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadencePrimaryButtonStyle(
                        tint: CadenceTheme.strength,
                        minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                        labelFont: CadenceType.primaryAction))
                    .accessibilityIdentifier("strength.lastTime.done")
                }
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(sets.enumerated()), id: \.offset) { index, set in
                        HStack {
                            Text("Set \(index + 1)")
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Spacer(minLength: 8)
                            Text(verbatim: SessionRenderModel.setLineText(set, unit: unit))
                                .cadenceFont(.bodySemiboldMonospaced)
                                .foregroundStyle(CadenceTheme.textPrimary)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        if index < sets.count - 1 { Divider() }
                    }
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
                Spacer(minLength: 0)
                if let first = sets.first, let useLine {
                    Button {
                        onUse(first)
                        dismiss()
                    } label: {
                        Text("Use \(useLine)").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadencePrimaryButtonStyle(
                        tint: CadenceTheme.strength,
                        minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                        labelFont: CadenceType.primaryAction))
                    .accessibilityIdentifier("strength.lastTime.use")
                }
            }
        }
        .accessibilityIdentifier("strength.lastTime.sheet")
    }
}

/// Plates sheet: per-side plate visual, bar row opening the existing plate math
/// / inventory tools, and Done (SPEC §4.6 `Plates`).
