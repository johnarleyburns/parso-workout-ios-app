import SwiftUI
import Foundation
import CadenceCore
import CadenceWorkoutFeatures

/// Plates and bar (SPEC §4.14): edits the existing device-local plate
/// inventory through the same `PlateInventorySheet` and `PlateInventoryStore`
/// used by the workout plate tools. There is no separate global bar-weight
/// setting in the product; bar weight follows the exercise/plate sheet.
struct PlatesAndBarSettingsView: View {
    @Environment(AppSettings.self) private var settings
    @State private var inventory: PlateInventory?
    @State private var showEditor = false

    private var profileID: String { "barbell" }

    private var activeInventory: PlateInventory {
        inventory ?? PlateInventoryStore().load(profileID: profileID, unit: settings.unit)
            ?? PlateInventory.example(profileID: profileID, unit: settings.unit)
    }

    var body: some View {
        List {
            Section {
                ForEach(Array(activeInventory.pairs.enumerated()), id: \.offset) { _, pair in
                    HStack {
                        Text("\(NSDecimalNumber(decimal: pair.weight).stringValue) \(settings.unit.abbreviation) pair")
                        Spacer()
                        Text("×\(pair.count)")
                            .monospacedDigit()
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                }
                Button("Edit plates") {
                    showEditor = true
                }
                .accessibilityIdentifier("settings.plates.edit")
            } header: {
                Text("Plates")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            } footer: {
                Text(activeInventory.confirmed
                     ? "Used for the plate-aware weight stepper and plate math."
                     : "Example plates are shown until you confirm your inventory.")
            }

            Section {
                HStack {
                    Text("Bar weight")
                    Spacer()
                    if let bar = activeInventory.barWeight {
                        Text("\(NSDecimalNumber(decimal: bar).stringValue) \(settings.unit.abbreviation)")
                            .foregroundStyle(CadenceTheme.textSecondary)
                    } else {
                        Text("Per exercise default")
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
            } header: {
                Text("Bar")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Plates and bar")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { loadInventory() }
        .onChange(of: settings.unit) { _, _ in loadInventory() }
        .sheet(isPresented: $showEditor) {
            PlateInventorySheet(inventory: Binding(
                get: { activeInventory },
                set: { updated in
                    inventory = updated
                    PlateInventoryStore().save(updated)
                }))
        }
        .accessibilityIdentifier("settings.platesAndBar.detail")
    }

    private func loadInventory() {
        inventory = PlateInventoryStore().load(profileID: profileID, unit: settings.unit)
            ?? PlateInventory.example(profileID: profileID, unit: settings.unit)
    }
}
