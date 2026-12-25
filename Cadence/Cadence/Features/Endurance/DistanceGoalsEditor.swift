import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Distance to reach each week. Empty means no goal.
struct DistanceGoalsEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @State private var values: [CardioType: Double] = [:]
    private let sports: [CardioType] = [.run, .walk, .cycle, .swim]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(sports) { sport in
                        LabeledContent {
                            HStack(spacing: 4) {
                                TextField("None", value: Binding(get: { values[sport] }, set: { values[sport] = $0 }),
                                          format: .number.precision(.fractionLength(0...1)))
                                    .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                                    .accessibilityLabel(Text(verbatim: sport.displayName))
                                    .accessibilityIdentifier("distanceGoal.\(sport.rawValue)")
                                Text(verbatim: unitName(sport)).foregroundStyle(CadenceTheme.textSecondary)
                            }
                        } label: {
                            Label { Text(verbatim: sport.displayName) } icon: { Image(systemName: sport.enduranceSymbol) }
                        }
                    }
                } footer: {
                    Text("Counts everything in your history: iPhone, Apple Watch, Garmin and imported files. Leave a sport empty for no goal.")
                }
            }
            .cadenceFont(.body)
            .navigationTitle("Weekly distance goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") {
                        for sport in sports {
                            ActivityPreferences.shared.setWeeklyGoal(values[sport].map { $0 * scale(sport) }, for: sport)
                        }
                        dismiss()
                    }
                    .accessibilityIdentifier("distanceGoal.save")
                }
            }
            .onAppear {
                for sport in sports {
                    values[sport] = ActivityPreferences.shared.weeklyGoal(for: sport)
                        .map { ($0 / scale(sport) * 10).rounded() / 10 }
                }
            }
        }
    }

    private func scale(_ sport: CardioType) -> Double {
        guard sport == .swim else { return DistanceFormat.unitMeters(settings.distanceUnit) }
        return settings.distanceUnit == .miles ? DistanceFormat.metersPerYard : 1
    }

    private func unitName(_ sport: CardioType) -> String {
        guard sport == .swim else { return settings.distanceUnit.abbreviation }
        return settings.distanceUnit == .miles ? "yd" : "m"
    }
}
