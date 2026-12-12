import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Compact, pre-first-set planning control. The wheel used to take a quarter of
/// the logging screen; the same presets now live in one menu chip and, after the
/// first set, only in the workout options sheet.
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

    private var currentTitle: String {
        options.first(where: { $0.ladder == scheme })?.title
            ?? scheme.map(String.init).joined(separator: "·")
    }

    var body: some View {
        HStack(spacing: 12) {
            Text("Rep scheme")
                .font(CadenceType.body)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Menu {
                ForEach(options) { preset in
                    Button {
                        onChange(preset.ladder)
                    } label: {
                        if preset.ladder == scheme {
                            Label(preset.title, systemImage: "checkmark")
                        } else {
                            Text(preset.title)
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(currentTitle)
                        .font(CadenceType.bodySemibold.monospacedDigit())
                    Image(systemName: "chevron.up.chevron.down")
                        .font(CadenceType.captionSemibold)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(.background.secondary, in: Capsule())
                .contentShape(Capsule())
            }
            .accessibilityIdentifier("session.repScheme")
            .accessibilityLabel("Rep scheme")
            .accessibilityValue(currentTitle)
            .transaction { $0.animation = nil }
        }
    }
}
