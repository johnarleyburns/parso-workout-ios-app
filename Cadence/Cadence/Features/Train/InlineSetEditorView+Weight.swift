import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension InlineSetEditorView {
    var weightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(config.bodyweight ? "Added weight" : "Weight")
                    .cadenceFont(.bodySemibold)
                    .fixedSize()
                // Plate/increment chips wrap in source order instead of
                // clipping inside a horizontal scroller.
                CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                    ForEach(ExpandedSetDraftModel.increments(for: config.unit), id: \.self) { value in
                        CadenceFilterPill(
                            title: incrementLabel(value),
                            isSelected: increment == value) {
                            increment = value
                        }
                        .accessibilityIdentifier("setEditor.weight.increment.\(displayID(value))")
                    }
                }
                .frame(minHeight: CGFloat(LayoutMetrics.chipMinHeight))
            }
            if config.bodyweight { Text("Bodyweight - added weight only").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    weightStepButton("−", label: "Decrease weight",
                                     identifier: "setEditor.weight.minus") {
                        hasExplicitWeightEntry = true
                        draft.adjustWeight(by: -increment)
                        Haptics.selection()
                    }
                    Button { typedWeight = weightText; keypadPresented = true } label: {
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            Text(weightText)
                                .scaledSystemFont(32, relativeTo: .title2, weight: .bold, design: .rounded)
                                .monospacedDigit()
                                .fixedSize(horizontal: false, vertical: true)
                            Text(config.unit.abbreviation).cadenceFont(.title)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("setEditor.weightValue")
                    .accessibilityValue("\(weightText) \(config.unit.abbreviation)")
                    weightStepButton("+", label: "Increase weight",
                                     identifier: "setEditor.weight.plus") {
                        hasExplicitWeightEntry = true
                        draft.adjustWeight(by: increment)
                        Haptics.selection()
                    }
                }
                VStack(spacing: 12) {
                    weightValueButton
                    HStack(spacing: 12) {
                        weightStepButton("−", label: "Decrease weight",
                                         identifier: "setEditor.weight.minus") {
                            hasExplicitWeightEntry = true
                            draft.adjustWeight(by: -increment)
                            Haptics.selection()
                        }
                        weightStepButton("+", label: "Increase weight",
                                         identifier: "setEditor.weight.plus") {
                            hasExplicitWeightEntry = true
                            draft.adjustWeight(by: increment)
                            Haptics.selection()
                        }
                    }
                }
            }
            if config.showsPlates {
                Button {
                    plateMathPresented = true
                } label: {
                    Label("Plate math", systemImage: "circle.grid.2x2")
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                }
                .buttonStyle(.plain)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityIdentifier("setEditor.weight.plateMath")
            }
            if let keypadError {
                Text(keypadError).cadenceFont(.caption).foregroundStyle(CadenceTheme.warning)
                    .accessibilityIdentifier("setEditor.weight.error")
            }
        }.cadenceCard()
        .sheet(isPresented: $plateMathPresented) {
            PlateMathSheet(
                unit: config.unit,
                initialTargetText: plateMathInitialTarget,
                initialBarWeight: barWeightOverrideKg ?? config.barWeightKg
                    ?? Exercise.defaultBarWeightKg) { plates, barKg in
                let formatted = ExpandedSetDraftModel.displayWeightText(
                    plates, hasExplicitEntry: true, bodyweight: false)
                typedWeight = formatted
                hasExplicitWeightEntry = true
                draft.setWeight(plates)
                barWeightOverrideKg = barKg
            }
        }
    }
    private var weightValueButton: some View {
        Button { typedWeight = weightText; keypadPresented = true } label: {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(weightText)
                    .scaledSystemFont(32, relativeTo: .title2, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                Text(config.unit.abbreviation).cadenceFont(.title)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("setEditor.weightValue")
        .accessibilityValue("\(weightText) \(config.unit.abbreviation)")
    }

    private var plateMathInitialTarget: String {
        let target = Double(typedWeight.replacingOccurrences(of: ",", with: ".")) ?? 0
        return target > 0 ? typedWeight : weightText
    }
}
