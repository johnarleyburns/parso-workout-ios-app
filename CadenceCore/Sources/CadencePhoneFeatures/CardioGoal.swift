import CadenceCore
import CadenceFeatures
import Foundation

/// How far along a distance goal is, for the live screen.
public struct LiveGoalProgress: Equatable, Sendable {
    public let goalMeters: Double
    public let coveredMeters: Double
    /// Moving time left at the average pace so far; nil until there is a pace.
    public let secondsLeft: TimeInterval?

    public var fraction: Double { min(1, max(0, coveredMeters / goalMeters)) }
    public var remainingMeters: Double { max(0, goalMeters - coveredMeters) }
    public var isReached: Bool { coveredMeters >= goalMeters }

    /// Too little distance says nothing about the pace.
    static let minimumMeters = 200.0

    public init?(goalMeters: Double?, coveredMeters: Double, movingSeconds: TimeInterval) {
        guard let goalMeters, goalMeters > 0 else { return nil }
        self.goalMeters = goalMeters
        self.coveredMeters = max(0, coveredMeters)
        secondsLeft = coveredMeters >= Self.minimumMeters && coveredMeters < goalMeters && movingSeconds > 0
            ? (goalMeters - coveredMeters) * movingSeconds / coveredMeters : nil
    }
}
