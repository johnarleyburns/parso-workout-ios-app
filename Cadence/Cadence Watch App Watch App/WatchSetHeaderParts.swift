import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Set progress title shown in the top-left toolbar ("Set 1/3" or "N sets").
struct WatchSetProgressLabel: View {
    let card: WatchSetCardState

    var body: some View {
        Text(verbatim: WatchSetHeaderFormat.progressTitle(card))
            .accessibilityLabel(Text(verbatim: WatchSetHeaderFormat.progressAccessibilityLabel(card)))
    }
}

enum WatchSetHeaderFormat {
    /// Toolbar title, e.g. "Set 1/3" for the planned set in progress.
    static func progressTitle(_ card: WatchSetCardState) -> String {
        if let ordinal = WatchSetEntryPolicy.ordinal(
            completedWorkingSets: card.exerciseProgress.completedSetCount,
            plannedWorkingSets: card.exerciseProgress.plannedSetCount,
            hasKnownTarget: card.exerciseProgress.plannedSetCount > 0) {
            switch ordinal {
            case .planned(let current, let total):
                return "Set \(current)/\(total)"
            case .completed(let completed):
                return "\(completed) sets"
            }
        }
        return "0 sets"
    }

    static func progressAccessibilityLabel(_ card: WatchSetCardState) -> String {
        if let ordinal = WatchSetEntryPolicy.ordinal(
            completedWorkingSets: card.exerciseProgress.completedSetCount,
            plannedWorkingSets: card.exerciseProgress.plannedSetCount,
            hasKnownTarget: card.exerciseProgress.plannedSetCount > 0) {
            switch ordinal {
            case .planned(let current, let total):
                return String(localized: "Set \(current) of \(total)")
            case .completed(let completed):
                return String(localized: "\(completed) sets")
            }
        }
        return String(localized: "0 sets")
    }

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
