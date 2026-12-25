import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Plate math calculator opened from the pending set weight section. It is a
/// read-only recommendation sheet: Apply writes only the parent draft's plate
/// load and bar override; only Log set commits a set.
struct PlateMathSheet: View {
    let profileID: String
    let unit: MeasurementUnitPreference
    let initialTargetText: String
    let initialBarWeight: Double
    let onApply: (_ plateLoadInDisplayUnit: Double, _ barWeightKg: Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var targetText: String
    @State private var inventory: PlateInventory
    @State private var selectedPlateTotal: Decimal?
    @State private var showingInventory = false

    init(profileID: String = "barbell",
         unit: MeasurementUnitPreference,
         initialTargetText: String,
         initialBarWeight: Double,
         onApply: @escaping (Double, Double) -> Void) {
        self.profileID = profileID
        self.unit = unit
        self.initialTargetText = initialTargetText
        self.initialBarWeight = initialBarWeight
        self.onApply = onApply
        _targetText = State(initialValue: initialTargetText)
        let stored = PlateInventoryStore().load(profileID: profileID, unit: unit)
        _inventory = State(initialValue: stored ?? PlateInventory.example(profileID: profileID, unit: unit))
    }

    private var target: Decimal? {
        Decimal(string: targetText.replacingOccurrences(of: ",", with: "."))
    }

    private var barWeight: Decimal {
        Decimal(string: String(format: "%.4f", WorkoutMath.display(initialBarWeight, in: unit))) ?? 0
    }

    private var outcome: PlateLoadOutcome {
        guard let target else { return .invalid(.invalidInput) }
        return PlateLoadSolver.solve(targetTotal: target, barWeight: barWeight, pairs: inventory.pairs)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                        Text("Target total")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                        TextField("Target", text: $targetText)
                            .keyboardType(.decimalPad)
                            .cadenceFont(.title)
                            .accessibilityIdentifier("plateMath.target")
                        HStack {
                            Text("Bar weight")
                            Spacer()
                            Text("\(format(barWeight)) \(unit.abbreviation)")
                                .monospacedDigit()
                        }
                        .cadenceFont(.body)
                        .accessibilityIdentifier("plateMath.bar")
                        Button {
                            showingInventory = true
                        } label: {
                            Label("Equipment", systemImage: "slider.horizontal.3")
                        }
                        .accessibilityIdentifier("plateMath.equipment")
                    }
                    .cadenceCard()

                    switch outcome {
                    case .invalid(.barExceedsTarget):
                        Text("The bar exceeds the target. Change the bar or increase the target.")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.warning)
                            .accessibilityIdentifier("plateMath.barExceeds")
                    case .invalid:
                        Text("Enter a valid target total.")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    case .exact(let option):
                        optionCard(option, identifier: "plateMath.exact")
                    case .approximate(let lower, let upper):
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            Text("Exact weight unavailable")
                                .cadenceFont(.bodySemibold)
                            Text("Choose a reachable total explicitly. Nothing changes until you apply.")
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            if let lower {
                                choiceButton(lower, label: String(localized: "Use \(format(lower.effectiveTotal))"))
                            }
                            if let upper {
                                choiceButton(upper, label: String(localized: "Use \(format(upper.effectiveTotal))"))
                            }
                        }
                        .cadenceCard()
                    }
                    if !inventory.confirmed {
                        Text("Using example plates. Confirm your equipment before applying.")
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    if let selected = appliedOption {
                        optionCard(selected, identifier: "plateMath.selected")
                        Button {
                            let plates = NSDecimalNumber(decimal: selected.plateTotal).doubleValue
                            let barKg = initialBarWeight
                            onApply(plates, barKg)
                            dismiss()
                        } label: {
                            Text("Apply to draft")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadencePrimaryButtonStyle())
                        .disabled(!inventory.confirmed && selected.plateTotal != 0)
                        .accessibilityIdentifier("plateMath.apply")
                    }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Plate math")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("plateMath.cancel")
                }
            }
            .sheet(isPresented: $showingInventory) {
                PlateInventorySheet(inventory: $inventory)
            }
            .accessibilityIdentifier("plateMath.sheet")
        }
    }

    private var appliedOption: PlateLoadOption? {
        switch outcome {
        case .exact(let option): return option
        case .approximate(let lower, let upper):
            if let selectedPlateTotal {
                if lower?.plateTotal == selectedPlateTotal { return lower }
                if upper?.plateTotal == selectedPlateTotal { return upper }
            }
            return nil
        case .invalid: return nil
        }
    }

    private func optionCard(_ option: PlateLoadOption, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            LabeledContent("Combined plates", value: "\(format(option.plateTotal)) \(unit.abbreviation)")
            LabeledContent("Plates · both sides", value: option.perSidePlates.map(format).joined(separator: " + "))
            LabeledContent("Load each side", value: "\(format(option.perSideTotal)) \(unit.abbreviation)")
            Text("Total: \(format(option.effectiveTotal)) \(unit.abbreviation)")
                .cadenceFont(.bodySemibold)
                .monospacedDigit()
        }
        .cadenceCard()
        .accessibilityIdentifier(identifier)
    }

    private func choiceButton(_ option: PlateLoadOption, label: String) -> some View {
        Button {
            selectedPlateTotal = option.plateTotal
        } label: {
            HStack {
                Text(label)
                Spacer()
                if selectedPlateTotal == option.plateTotal {
                    Image(systemName: "checkmark")
                }
            }
            .frame(minHeight: CadenceTheme.hitTarget)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("plateMath.choice.\(format(option.effectiveTotal))")
    }

    private func format(_ value: Decimal) -> String {
        let number = NSDecimalNumber(decimal: value)
        return number.stringValue
    }
}
