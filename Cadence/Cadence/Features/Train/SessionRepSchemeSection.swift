import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Workout-face Rep Scheme picker. The wheel intentionally exposes every scheme
/// in one scroll; changing it updates unstarted movements only.
struct SessionRepSchemeSection: View {
    let scheme: [Int]
    let onChange: ([Int]) -> Void

    private var options: [RepSchemePreset] {
        var all = RepSchemePreset.all
        if !all.contains(where: { $0.ladder == scheme }) {
            all.append(RepSchemePreset(ladder: scheme))
        }
        return all
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Rep Scheme")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Picker("Rep Scheme", selection: Binding(
                get: { scheme },
                set: { onChange($0) })) {
                ForEach(options) { preset in
                    Text(preset.title)
                        .font(.body.monospacedDigit())
                        .tag(preset.ladder)
                }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .frame(maxWidth: .infinity)
            .frame(height: 92)
            .clipped()
            .accessibilityIdentifier("session.repScheme")
            .accessibilityLabel("Rep Scheme")
        }
    }
}
