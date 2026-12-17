import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Set progress label ("Set 1/3 ›" or "N sets") for the live set card.
struct WatchSetProgressLabel: View {
    let card: WatchSetCardState

    var body: some View {
        Group {
            if let ordinal = WatchSetEntryPolicy.ordinal(
                completedWorkingSets: card.exerciseProgress.completedSetCount,
                plannedWorkingSets: card.exerciseProgress.plannedSetCount,
                hasKnownTarget: card.exerciseProgress.plannedSetCount > 0) {
                switch ordinal {
                case .planned(let current, let total):
                    Text(verbatim: "Set \(current)/\(total) ›")
                        .accessibilityLabel(Text("Set \(current) of \(total)"))
                case .completed(let completed):
                    Text("\(completed) sets")
                }
            } else {
                Text("0 sets")
            }
        }
        .watchBodyBold()
        .foregroundStyle(WatchTone.primary)
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

enum WatchSetHeaderFormat {
    /// Compact "Last 185 × 8" label without unit/rest noise.
    static func shortLastTime(_ card: WatchSetCardState) -> String? {
        guard let raw = card.lastTimeText else { return nil }
        var value = raw.replacingOccurrences(of: "Last time ", with: "Last ")
        if let range = value.range(of: " · ") { value = String(value[..<range.lowerBound]) }
        if !card.unitText.isEmpty {
            value = value.replacingOccurrences(of: " \(card.unitText)", with: "")
        }
        return value
    }
}
