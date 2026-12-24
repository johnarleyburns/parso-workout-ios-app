import CadenceFeatures
import Foundation
import CadenceCore

/// Semantic ring colour for the Watch This Week page; the view maps it to a `Color`.
public enum WatchWeekRingTone: Sendable, Equatable {
    /// Nothing logged yet.
    case red
    /// Some progress, below the minimum.
    case yellow
    /// Between the minimum and the upper limit.
    case lightGreen
    /// At or beyond the upper limit.
    case green
}

/// One of the This Week rings (Strength sets, Cardio minutes, Yoga minutes) with its label text parts.
public struct WatchWeekRing: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable { case strength, cardio, yoga }
    public let kind: Kind
    public let value: Double
    public let minimum: Double
    public let target: Double
    public var id: Kind { kind }

    public init(kind: Kind, value: Double, minimum: Double, target: Double) {
        self.kind = kind
        self.value = max(0, value)
        self.minimum = max(0, minimum)
        self.target = max(0, target)
    }

    /// Ring fill, 0…1 of the upper limit.
    public var progress: Double { target > 0 ? min(1, value / target) : 0 }

    public var tone: WatchWeekRingTone {
        let role = switch kind {
        case .strength: WeeklyActivityColor.strength(value)
        case .cardio: WeeklyActivityColor.cardio(value)
        case .yoga: WeeklyActivityColor.yoga(value)
        }
        return switch role {
        case .red: .red
        case .yellow: .yellow
        case .lightGreen: .lightGreen
        case .green: .green
        }
    }

    /// Whole number for display ("12"); fractional fractional-set credit is rounded.
    public var displayValue: Int { Int(value.rounded()) }
}

public enum WatchWeekRings {
    /// Strength first, then cardio, then yoga. Cardio uses the 150/300 guideline scale shared with the phone;
    /// strength thresholds come from the phone because they scale with the muscle groups tracked.
    public static func rings(from summary: WatchSync.WeekSummary?) -> [WatchWeekRing] {
        rings(baseline: summary, overlays: [], currentWeekKey: "")
    }

    /// The phone baseline plus any unresolved local overlays for the current week only.
    /// Overlay targets/minimums never change: only the displayed values grow, so a
    /// disconnected completion is visible immediately without re-deriving thresholds.
    public static func rings(
        baseline: WatchSync.WeekSummary?,
        overlays: [WatchWeekLocalOverlay],
        currentWeekKey: String
    ) -> [WatchWeekRing] {
        let summary = baseline ?? WatchSync.WeekSummary(
            sets: 0, setsMinimum: 0, setsTarget: 0, cardioMinutes: 0, updatedAt: .distantPast)
        let minimum = summary.setsMinimum > 0 ? summary.setsMinimum : WeeklySetProgress.minimum
        let target = summary.setsTarget > 0 ? summary.setsTarget : WeeklySetProgress.maximum
        let cardioTarget = summary.cardioTargetMinutes > 0
            ? summary.cardioTargetMinutes : WeeklyCardioProgress.target
        let current = overlays.filter { $0.weekKey == currentWeekKey }
        let overlaySets = current.reduce(0.0) { $0 + $1.sets }
        let overlayCardio = current.reduce(0.0) { $0 + $1.moderateEquivalentMinutes }
        let overlayYoga = current.reduce(0.0) { $0 + ($1.yogaMinutes ?? 0) }
        let yogaTarget = summary.yogaTargetMinutes > 0 ? summary.yogaTargetMinutes : 150
        return [
            WatchWeekRing(kind: .strength, value: summary.sets + overlaySets, minimum: minimum, target: target),
            WatchWeekRing(kind: .cardio, value: summary.cardioMinutes + overlayCardio,
                          minimum: WeeklyCardioProgress.minimum, target: cardioTarget),
            WatchWeekRing(kind: .yoga, value: summary.yogaMinutes + overlayYoga,
                          minimum: min(90, yogaTarget), target: yogaTarget),
        ]
    }
}
