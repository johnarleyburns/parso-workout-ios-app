import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

struct WatchSetMetricFields: View {
    let weightText: String
    let unitText: String
    let reps: Int
    let focus: WatchSetCardField
    let isNonWeighted: Bool
    let isAccessibilitySize: Bool
    let weightAccessibilityName: Text
    let repsAccessibilityName: Text
    let weightHint: Text
    let repsHint: Text
    let weightID: String
    let repsID: String
    let nonWeightedID: String
    let onFocusWeight: () -> Void
    let onFocusReps: () -> Void
    var onDoubleTapWeight: (() -> Void)? = nil
    var onDoubleTapReps: (() -> Void)? = nil

    var body: some View {
        WatchSetFieldsLayout(spacing: 4,
                             stacked: WatchSetCardMetricLayout.fields(
                                isAccessibilitySize: isAccessibilitySize) == .stacked) {
            if isNonWeighted {
                nonWeightedLabel
            } else {
                weightField
            }
            repsField
        }
    }

    private var weightField: some View {
        WatchMetricField(
            value: weightText,
            unit: unitText,
            isFocused: focus == .weight,
            accessibilityName: weightAccessibilityName,
            hint: weightHint,
            onFocus: onFocusWeight,
            onDoubleTap: onDoubleTapWeight)
            .accessibilityIdentifier(weightID)
    }

    private var repsField: some View {
        WatchMetricField(
            value: "\(reps)",
            unit: String(localized: "reps"),
            isFocused: focus == .reps || isNonWeighted,
            accessibilityName: repsAccessibilityName,
            hint: repsHint,
            onFocus: onFocusReps,
            onDoubleTap: onDoubleTapReps)
            .accessibilityIdentifier(repsID)
    }

    private var nonWeightedLabel: some View {
        Text(weightText == "BW" ? "BW" : "Non-\nWeighted")
            .watchCaptionSemibold()
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityLabel(weightText == "BW" ? "Bodyweight, no external load" : "Non-weighted movement")
            .accessibilityIdentifier(nonWeightedID)
    }
}
