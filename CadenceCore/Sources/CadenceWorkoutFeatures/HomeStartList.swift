import Foundation
import CadenceCore

/// One row of the Today start list. `.more` is rendered separately because it
/// opens the full cardio catalog instead of starting a workout.
public enum HomeStartRow: Equatable, Identifiable, Sendable {
    case choice(HomeWorkoutStartChoice)
    case more

    public var id: String {
        switch self {
        case .choice(let choice): return choice.id
        case .more: return "more"
        }
    }
}

public enum HomeStartList {
    public static let recentCardioLimit = 3

    /// The three most recently logged cardio types (deduplicated, most recent
    /// first), padded with canonical concrete cardio types for a new install.
    public static func recentChoices(recentCardio: [WorkoutType]) -> [HomeWorkoutStartChoice] {
        var picks: [WorkoutType] = []
        for type in recentCardio where type != .weights && type != .other && type != .hiit && !picks.contains(type) {
            picks.append(type)
            if picks.count == recentCardioLimit { break }
        }
        for fallback in paddingOrder where picks.count < recentCardioLimit {
            if !picks.contains(fallback) { picks.append(fallback) }
        }
        return picks.map { .cardio($0) }
    }

    /// The two immediate starts, the three most recently logged cardio types
    /// (deduplicated, most recent first), then More. Short histories are padded
    /// with canonical concrete cardio types.
    public static func rows(recentCardio: [WorkoutType]) -> [HomeStartRow] {
        [
            .choice(.strength(.quick)),
            .choice(.quickCardio),
        ] + recentChoices(recentCardio: recentCardio).map { HomeStartRow.choice($0) }
          + [.more]
    }

    /// Every cardio choice, alphabetically by its displayed title.
    public static func moreChoices() -> [HomeWorkoutStartChoice] {
        HomeWorkoutStartChoice.cardioChoices.sorted {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// Deterministic padding so a new install still shows three concrete rows.
    /// HIIT is intentionally absent; interval training lives inside each type.
    public static let paddingOrder: [WorkoutType] = [
        .run, .walk, .cycle, .rowing, .swim, .elliptical, .stairClimber, .boxing
    ]
}
