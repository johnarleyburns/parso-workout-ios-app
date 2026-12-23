import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct StrengthPlatesSheet: View {
    let exerciseName: String
    let unit: MeasurementUnitPreference
    /// Current draft plate load (bar excluded), in display units.
    let targetDisplayWeight: Double
    let barWeightKg: Double
    let profileID: String
    let onApplyPlateMath: (Double, Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var editor: PlateStackEditor
    @State private var didChange = false

    init(exerciseName: String,
         unit: MeasurementUnitPreference,
         targetDisplayWeight: Double,
         barWeightKg: Double,
         profileID: String,
         onApplyPlateMath: @escaping (Double, Double) -> Void) {
        self.exerciseName = exerciseName
        self.unit = unit
        self.targetDisplayWeight = targetDisplayWeight
        self.barWeightKg = barWeightKg
        self.profileID = profileID
        self.onApplyPlateMath = onApplyPlateMath
        let barDisplay = WorkoutMath.display(barWeightKg, in: unit)
        _editor = State(initialValue: PlateStackEditor(
            unit: unit,
            barWeightKg: barWeightKg,
            targetTotalDisplay: targetDisplayWeight + barDisplay))
    }

    private var perSidePlates: [Decimal] { editor.perSidePlateList }

    private var barText: String {
        Format.weight(barWeightKg, unit: unit, decimals: 0)
    }

    var body: some View {
        StrengthSheetChrome(title: String(localized: "Plates, each side")) {
            VStack(spacing: 12) {
                plateVisual
                Text(verbatim: "\(format(editor.totalDisplay)) \(unit.abbreviation)")
                    .cadenceFont(.title)
                    .monospacedDigit()
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityLabel("Total weight \(format(editor.totalDisplay)) \(unit.abbreviation)")
                    .accessibilityIdentifier("strength.plates.total")
                HStack {
                    Text("Bar")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Spacer(minLength: 8)
                    Text(verbatim: "\(barText) bar")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .padding(.horizontal, CadenceTheme.cardInset)
                .frame(minHeight: 36)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("strength.plates.bar")
                plateControls
                Button {
                    applyAndDismiss()
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: CadenceTheme.strength,
                    minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .accessibilityIdentifier("strength.plates.done")
            }
        }
        .accessibilityIdentifier("strength.plates.sheet")
        .onDisappear {
            if didChange {
                didChange = false
                onApplyPlateMath(NSDecimalNumber(decimal: editor.rawPlateLoadDisplay).doubleValue,
                                 barWeightKg)
            }
        }
    }

    private var plateControls: some View {
        VStack(spacing: 0) {
            ForEach(Array(editor.counts.enumerated()), id: \.element.id) { index, row in
                HStack(spacing: 8) {
                    Button {
                        adjust(row.weight, by: -1)
                    } label: {
                        Image(systemName: "minus")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(row.count == 0)
                    .accessibilityLabel("Remove \(format(row.weight)) plate from each side")
                    .accessibilityIdentifier("strength.plates.minus.\(format(row.weight))")

                    Text(verbatim: "\(format(row.weight))")
                        .cadenceFont(.bodySemibold)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .frame(maxWidth: .infinity)
                    Text(verbatim: "×\(row.count)")
                        .cadenceFont(.caption)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(minWidth: 28, alignment: .trailing)
                    Button {
                        adjust(row.weight, by: 1)
                    } label: {
                        Image(systemName: "plus")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add \(format(row.weight)) plate to each side")
                    .accessibilityIdentifier("strength.plates.plus.\(format(row.weight))")
                }
                .padding(.horizontal, 4)
                .frame(minHeight: 44)
                if index < editor.counts.count - 1 {
                    Divider().overlay(CadenceTheme.separator)
                }
            }
        }
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("strength.plates.controls")
    }

    private func adjust(_ weight: Decimal, by delta: Int) {
        if editor.adjust(weight: weight, by: delta) {
            didChange = true
            Haptics.selection()
        }
    }

    private func applyAndDismiss() {
        didChange = false
        onApplyPlateMath(NSDecimalNumber(decimal: editor.rawPlateLoadDisplay).doubleValue,
                         barWeightKg)
        dismiss()
    }

    private var plateVisual: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .bottom) {
                Capsule()
                    .fill(CadenceTheme.elevated)
                    .frame(height: 6)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(perSidePlates.enumerated()), id: \.offset) { _, plate in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(plateFill(plate))
                            .frame(width: 18,
                                   height: CGFloat(28 + min(Double(truncating: NSDecimalNumber(decimal: plate)), 60)))
                    }
                }
                .padding(.bottom, 4)
            }
            .padding(.top, 24)
            .frame(minHeight: 110)
            .frame(maxWidth: .infinity)
            .background(CadenceTheme.card,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                             style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Plates, each side")
            .accessibilityValue(perSidePlates.map(formatDecimal).joined(separator: " + "))
            HStack(spacing: 12) {
                ForEach(Array(perSidePlates.enumerated()), id: \.offset) { _, plate in
                    Text(verbatim: formatDecimal(plate))
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
        }
    }

    private func plateFill(_ plate: Decimal) -> Color {
        let value = Double(truncating: NSDecimalNumber(decimal: plate))
        if value >= 20 { return CadenceTheme.pace }
        if value >= 10 { return CadenceTheme.strength }
        return CadenceTheme.warning
    }

    private func format(_ value: Decimal) -> String {
        let double = NSDecimalNumber(decimal: value).doubleValue
        let rounded = (double * 100).rounded() / 100
        if rounded == rounded.rounded() { return String(format: "%.0f", rounded) }
        var text = String(format: "%.2f", rounded)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    private func formatDecimal(_ value: Decimal) -> String {
        format(value)
    }
}

/// How-to sheet: start / finish figures, MAIN and HELPING muscles, three
/// instructions, and Got it (SPEC §4.6 `Howto` / `Fresh`).
struct StrengthHowToSheet: View {
    let exercise: Exercise
    let onDone: () -> Void

    private var directMuscles: [MuscleGroup] {
        let direct = exercise.directMuscles.isEmpty
            ? MuscleGroup.canonicalize(exercise.primaryMuscles) : exercise.directMuscles
        return MuscleGroup.sorted(Array(Set(direct)))
    }

    private var helpingMuscles: [MuscleGroup] {
        let direct = Set(directMuscles)
        let indirect = exercise.indirectMuscles.isEmpty
            ? MuscleGroup.canonicalize(exercise.secondaryMuscles) : exercise.indirectMuscles
        return MuscleGroup.sorted(Array(Set(indirect).subtracting(direct)))
    }

    private var steps: [String] {
        Array(exercise.localizedInstructions.prefix(3))
    }

    var body: some View {
        StrengthSheetChrome(title: exercise.name.localizedExerciseName) {
            VStack(spacing: 12) {
            ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ExercisePhotoRow(imageName: exercise.imageName
                                     ?? ExerciseLibrary.template(matching: exercise.name)?.imageName,
                                 exerciseID: exercise.id,
                                 customPhotoCount: exercise.customPhotoData.count,
                                 slotPrefix: "strength.howto.photo")
                HStack(spacing: 8) {
                    Text("Start").cadenceFont(.caption).frame(maxWidth: .infinity)
                    Text("Finish").cadenceFont(.caption).frame(maxWidth: .infinity)
                }
                .foregroundStyle(CadenceTheme.textSecondary)
                HStack(alignment: .center, spacing: 12) {
                    MuscleCoverageDiagram(
                        direct: Set(directMuscles),
                        indirect: Set(helpingMuscles),
                        height: 150,
                        showsLabels: false,
                        showsLegend: false)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("MAIN")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        ForEach(directMuscles, id: \.self) { muscle in
                            Text(verbatim: muscle.displayName)
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.onAccent)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(CadenceTheme.strength, in: Capsule())
                        }
                        Text("HELPING")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        ForEach(helpingMuscles, id: \.self) { muscle in
                            Text(verbatim: muscle.displayName)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(CadenceTheme.elevated, in: Capsule())
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(CadenceTheme.cardInset)
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("strength.howto.muscles")

                if !steps.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            Text(verbatim: step)
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 10)
                            if index < steps.count - 1 { Divider() }
                        }
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                    .accessibilityIdentifier("strength.howto.steps")
                }
            }
            }
            Button(action: onDone) {
                Text("Got it").frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle(
                tint: CadenceTheme.strength,
                minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                labelFont: CadenceType.primaryAction))
            .accessibilityIdentifier("strength.howto.done")
            }
            .frame(maxHeight: .infinity)
        }
        .accessibilityIdentifier("strength.howto.sheet")
    }
}

