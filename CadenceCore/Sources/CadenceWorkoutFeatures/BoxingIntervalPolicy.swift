import CadenceCore
import Foundation

/// Phone boxing setup contract. Keeps the shipped phone defaults, ranges and
/// timing increment separate from the Watch's narrower picker so a received
/// Watch session (for example 6 × 3 min / 60 s) is never clamped on phone.
public enum BoxingIntervalPolicy {
    public struct Defaults: Equatable, Sendable {
        public let rounds: Int
        public let workSeconds: Int
        public let restSeconds: Int
    }

    public static let phoneDefaults = Defaults(rounds: 8, workSeconds: 180, restSeconds: 60)
    public static let roundRange = 1...30
    public static let workRange = 10...600
    public static let restRange = 0...300
    public static let phoneStepSeconds = 30

    public static func clampRounds(_ value: Int) -> Int {
        min(max(value, roundRange.lowerBound), roundRange.upperBound)
    }

    public static func clampWork(_ value: Int) -> Int {
        min(max(value, workRange.lowerBound), workRange.upperBound)
    }

    public static func clampRest(_ value: Int) -> Int {
        min(max(value, restRange.lowerBound), restRange.upperBound)
    }

    public static func plan(rounds: Int, workSeconds: Int, restSeconds: Int,
                            warmupMinutes: Int, cooldownMinutes: Int) -> IntervalPlan {
        .custom(name: "Boxing",
                warmup: TimeInterval(max(0, warmupMinutes) * 60),
                rounds: clampRounds(rounds),
                work: TimeInterval(clampWork(workSeconds)),
                rest: TimeInterval(clampRest(restSeconds)),
                cooldown: TimeInterval(max(0, cooldownMinutes) * 60))
    }

    /// A received plan is preserved exactly; only its name/modality is used.
    public static func preserved(_ plan: IntervalPlan) -> IntervalPlan { plan }
}
