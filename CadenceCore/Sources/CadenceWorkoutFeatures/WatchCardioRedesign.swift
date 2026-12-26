import CadenceFeatures
import Foundation
import CadenceCore

/// Watch redesign §5 I1 — an interval phase is colour **and** word: red Work, green Rest, amber in
/// the last seconds of work, blue for warm-up/cool-down. The view maps the tone to colours; this
/// keeps the mapping (and its accessibility word) testable without SwiftUI.
public enum WatchIntervalPhaseTone: String, Equatable, Sendable {
    case work, ending, rest, easy

    public static func tone(for state: FullScreenColorState) -> WatchIntervalPhaseTone {
        switch state {
        case .work: .work
        case .warning, .imminent: .ending
        case .rest: .rest
        case .neutral: .easy
        }
    }
}

/// Watch redesign §5 I2 — the plan's target under the steady-cardio metrics ("Planned: 30 min ·
/// Zone 2"), or nil when nothing was planned.
public enum WatchCardioPlanTarget {
    public static func text(durationSeconds: Int?, zone: Int?) -> String? {
        var parts: [String] = []
        if let durationSeconds, durationSeconds > 0 {
            parts.append({
                #if os(Linux)
                "\(max(1, durationSeconds / 60)) min"
                #else
                String(localized: "\(max(1, durationSeconds / 60)) min", bundle: FeatureLocalization.bundle)
                #endif
            }())
        }
        if let zone, (1...5).contains(zone) { parts.append({
            #if os(Linux)
            "Zone \(zone)"
            #else
            String(localized: "Zone \(zone)", bundle: FeatureLocalization.bundle)
            #endif
        }()) }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " · ")
    }

    /// 0...1 progress towards the planned duration, for the hairline under the target.
    public static func progress(elapsed: TimeInterval, durationSeconds: Int?) -> Double? {
        guard let durationSeconds, durationSeconds > 0 else { return nil }
        return min(1, max(0, elapsed / Double(durationSeconds)))
    }

    /// Remaining time for a defined-duration workout, clamped at zero.
    public static func remaining(elapsed: TimeInterval, durationSeconds: Int?) -> TimeInterval? {
        guard let durationSeconds, durationSeconds > 0 else { return nil }
        return max(0, Double(durationSeconds) - max(0, elapsed))
    }
}

extension WorkoutConfigurationSpec {
    /// 0...1 towards the time or distance goal, or nil without one.
    public func goalProgress(elapsed: TimeInterval, distanceMeters: Double) -> Double? {
        if let plannedDistanceMeters, plannedDistanceMeters > 0 {
            return min(1, max(0, distanceMeters / plannedDistanceMeters))
        }
        return WatchCardioPlanTarget.progress(elapsed: elapsed, durationSeconds: plannedDurationSeconds)
    }

    /// "5K" for a distance goal.
    public func distanceGoalTitle(type: CardioType, unit: DistanceUnitPreference) -> String? {
        guard let plannedDistanceMeters, plannedDistanceMeters > 0 else { return nil }
        return CardioGoalPreset.title(meters: plannedDistanceMeters, type: type, unit: unit)
    }

    /// Halfway and reached, for the goal this workout has.
    public var goalCues: GoalCueTracker? {
        GoalCueTracker(goalMeters: plannedDistanceMeters ?? plannedDurationSeconds.map(Double.init))
    }
}

extension WorkoutConfigurationSpec.CardioKind {
    public var cardioType: CardioType {
        switch self {
        case .run: .run
        case .walk: .walk
        case .cycle: .cycle
        case .swim: .swim
        case .hiit: .hiit
        case .boxing: .boxing
        case .rowing: .rowing
        case .elliptical: .elliptical
        case .stairClimber: .stairClimber
        case .dance: .dance
        case .other, .strength: .other
        }
    }
}
