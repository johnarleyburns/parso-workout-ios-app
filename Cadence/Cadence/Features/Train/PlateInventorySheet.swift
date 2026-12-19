import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Editable per-profile/unit matching-pair inventory. Confirming here updates
/// only this calculator's staged inventory, never a global exercise default.
struct PlateInventorySheet: View {
    @Binding var inventory: PlateInventory
    @Environment(\.dismiss) private var dismiss
    @State private var draftPairs: [PlatePairInventory] = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(draftPairs.enumerated()), id: \.offset) { index, pair in
                        Stepper(value: Binding(
                            get: { draftPairs[index].count },
                            set: { draftPairs[index] = PlatePairInventory(weight: pair.weight, count: $0) }
                        ), in: 0...20) {
                            Text("\(NSDecimalNumber(decimal: pair.weight).stringValue) \(inventory.unit.abbreviation) pairs")
                        }
                    }
                    Button("Add example pair") {
                        let next: Decimal = inventory.unit == .pounds ? 10 : 5
                        draftPairs.append(PlatePairInventory(weight: next, count: 1))
                    }
                } header: {
                    Text("Pairs available")
                } footer: {
                    Text("Each count is a matched pair: the plate appears on both sides of the bar.")
                }
            }
            .navigationTitle("Equipment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use this setup") {
                        inventory = PlateInventory(profileID: inventory.profileID,
                                                   unit: inventory.unit,
                                                   pairs: draftPairs,
                                                   confirmed: true,
                                                   barWeight: inventory.barWeight)
                        PlateInventoryStore().save(inventory)
                        dismiss()
                    }
                    .accessibilityIdentifier("plateInventory.confirm")
                }
            }
            .onAppear { draftPairs = inventory.pairs }
            .accessibilityIdentifier("plateInventory.sheet")
        }
    }
}
