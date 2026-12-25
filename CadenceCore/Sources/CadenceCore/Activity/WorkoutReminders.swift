import Foundation

/// Halfway to a distance goal and reaching it, each reported once.
public struct GoalCueTracker: Equatable, Sendable {
    public enum Cue: Equatable, Sendable { case halfway, reached }

    public let goalMeters: Double
    private var saidHalfway = false
    private var saidReached = false

    public init?(goalMeters: Double?) {
        guard let goalMeters, goalMeters > 0 else { return nil }
        self.goalMeters = goalMeters
    }

    public mutating func update(distanceMeters: Double) -> Cue? {
        if distanceMeters >= goalMeters, !saidReached {
            (saidHalfway, saidReached) = (true, true)
            return .reached
        }
        if distanceMeters >= goalMeters / 2, !saidHalfway {
            saidHalfway = true
            return .halfway
        }
        return nil
    }
}

/// Notices someone who set off again with the workout still paused, the usual
/// way miles go missing. Fires once per pause.
public struct PausedMovementDetector: Equatable, Sendable {
    /// Farther than anyone wanders at a traffic light or a water fountain.
    public static let distance = 100.0
    public static let maximumInaccuracy = 30.0

    private var origin: LocationFix?
    public private(set) var hasMoved = false

    public init() {}

    /// Returns true the moment movement is certain.
    public mutating func add(_ fix: LocationFix) -> Bool {
        guard !hasMoved, fix.horizontalAccuracy >= 0,
              fix.horizontalAccuracy <= Self.maximumInaccuracy else { return false }
        guard let origin else { self.origin = fix; return false }
        guard GeoMath.distance(lat1: origin.lat, lon1: origin.lon,
                               lat2: fix.lat, lon2: fix.lon) >= Self.distance else { return false }
        hasMoved = true
        return true
    }
}
