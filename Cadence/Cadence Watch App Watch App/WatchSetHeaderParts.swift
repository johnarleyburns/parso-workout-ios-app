import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

enum WatchSetHeaderFormat {
    /// Which set this is, shown under the exercise name: "Set 1 of 3".
    static func progressText(_ card: WatchSetCardState) -> String {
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
