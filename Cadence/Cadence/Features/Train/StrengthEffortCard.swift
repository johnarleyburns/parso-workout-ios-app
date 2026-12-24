import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Optional RPE / RIR entry on the set card, below the reps. Tapping the
/// selected value again clears it, so effort never has to be recorded.
struct StrengthEffortCard: View {
    let effortMode: WatchEffortMode
    let selectedRPE: Double?
    let onSelectEffort: (RestEffortChoice) -> Void
    let onSelectEffortMode: (WatchEffortMode) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: CadenceTheme.chipGap) {
                Text(effortMode == .rir ? LocalizedStringKey("Reps left?") : LocalizedStringKey("RPE"))
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                Spacer(minLength: 6)
                ForEach(WatchEffortMode.allCases) { mode in
                    let selected = effortMode == mode
                    Button {
                        onSelectEffortMode(mode)
                    } label: {
                        Text(verbatim: mode.displayName)
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(selected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 30)
                            .background(selected ? CadenceTheme.strength : CadenceTheme.elevated,
                                        in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("strength.set.effortMode.\(mode.rawValue)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            HStack(spacing: CadenceTheme.chipGap) {
                ForEach(RestEffortChoice.choices(for: effortMode)) { choice in
                    let isSelected = selectedRPE.flatMap {
                        RestEffortChoice.choice(forRPE: $0)
                    } == choice
                    Button {
                        onSelectEffort(choice)
                    } label: {
                        Text(verbatim: choice.label(mode: effortMode))
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(isSelected ? CadenceTheme.onAccent : CadenceTheme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                            .background(isSelected ? CadenceTheme.strength : CadenceTheme.elevated,
                                        in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("strength.set.effort.\(choice.rawValue)")
                    .accessibilityLabel(Text(verbatim: "\(effortMode.displayName) \(choice.label(mode: effortMode))"))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, CadenceTheme.cardInset)
        .padding(.vertical, 10)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("strength.set.effort")
    }
}
