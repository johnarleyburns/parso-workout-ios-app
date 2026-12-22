import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct StrengthPlatesSheet: View {
    let exerciseName: String
    let unit: MeasurementUnitPreference
    let targetDisplayWeight: Double
    let barWeightKg: Double
    let profileID: String
    let onApplyPlateMath: (Double, Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var showPlateMath = false

    private var barDisplay: Decimal {
        let value = WorkoutMath.display(barWeightKg, in: unit)
        return Decimal(string: String(format: "%.4f", value)) ?? Decimal(0)
    }

    private var targetText: String {
        let value = targetDisplayWeight + WorkoutMath.display(barWeightKg, in: unit)
        return String(format: "%.2f", value)
            .replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\.$", with: "", options: .regularExpression)
    }

    private var perSidePlates: [Decimal] {
        let target = Decimal(string: String(format: "%.4f", targetDisplayWeight + WorkoutMath.display(barWeightKg, in: unit))) ?? Decimal(0)
        let loaded = PlateInventoryStore().load(profileID: profileID, unit: unit)
            ?? PlateInventory.example(profileID: profileID, unit: unit)
        if case .exact(let option) = PlateLoadSolver.solve(targetTotal: target,
                                                            barWeight: barDisplay,
                                                            pairs: loaded.pairs) {
            return option.perSidePlates
        }
        return []
    }

    private var barText: String {
        Format.weight(barWeightKg, unit: unit, decimals: 0)
    }

    var body: some View {
        StrengthSheetChrome(title: String(localized: "Plates, each side")) {
            VStack(spacing: 16) {
                plateVisual
                Button {
                    showPlateMath = true
                } label: {
                    HStack {
                        Text("Bar")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 8)
                        Text(verbatim: barText)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Image(systemName: "chevron.right")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("strength.plates.bar")
                Spacer(minLength: 0)
                Button {
                    dismiss()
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
        .sheet(isPresented: $showPlateMath) {
            PlateMathSheet(profileID: profileID, unit: unit,
                           initialTargetText: targetText,
                           initialBarWeight: barWeightKg) { plates, barKg in
                onApplyPlateMath(plates, barKg)
            }
        }
        .accessibilityIdentifier("strength.plates.sheet")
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

    private func formatDecimal(_ value: Decimal) -> String {
        NSDecimalNumber(decimal: value).stringValue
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

