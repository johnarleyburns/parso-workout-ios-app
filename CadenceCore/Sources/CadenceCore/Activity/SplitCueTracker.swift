import Foundation

/// A kilometer or mile that was just completed.
public struct SplitCue: Equatable, Sendable {
    public let index: Int
    public let seconds: TimeInterval
    public let unit: DistanceUnitPreference
    public init(index: Int, seconds: TimeInterval, unit: DistanceUnitPreference) {
        self.index = index
        self.seconds = seconds
        self.unit = unit
    }
}

/// Watches distance grow and reports each full unit once, with its own time.
public struct SplitCueTracker: Equatable, Sendable {
    public let unit: DistanceUnitPreference
    private var completed = 0
    private var lastBoundarySeconds: TimeInterval = 0
    private var previous: (distance: Double, seconds: TimeInterval) = (0, 0)

    public init(unit: DistanceUnitPreference) { self.unit = unit }

    public static func == (a: SplitCueTracker, b: SplitCueTracker) -> Bool {
        a.unit == b.unit && a.completed == b.completed && a.lastBoundarySeconds == b.lastBoundarySeconds
            && a.previous == b.previous
    }

    /// `movingSeconds` leaves pauses out. Returns the newest split crossed.
    public mutating func update(distanceMeters: Double, movingSeconds: TimeInterval) -> SplitCue? {
        let length = DistanceFormat.unitMeters(unit)
        var cue: SplitCue?
        while distanceMeters >= Double(completed + 1) * length {
            let boundary = Double(completed + 1) * length
            let gained = distanceMeters - previous.distance
            let fraction = gained > 0 ? min(1, max(0, (boundary - previous.distance) / gained)) : 1
            let at = previous.seconds + (movingSeconds - previous.seconds) * fraction
            completed += 1
            cue = SplitCue(index: completed, seconds: max(0, at - lastBoundarySeconds), unit: unit)
            lastBoundarySeconds = at
        }
        previous = (max(previous.distance, distanceMeters), movingSeconds)
        return cue
    }

    /// Continues from a workout already under way without announcing old splits.
    public mutating func catchUp(distanceMeters: Double, movingSeconds: TimeInterval) {
        completed = Int(distanceMeters / DistanceFormat.unitMeters(unit))
        lastBoundarySeconds = movingSeconds
        previous = (distanceMeters, movingSeconds)
    }
}
