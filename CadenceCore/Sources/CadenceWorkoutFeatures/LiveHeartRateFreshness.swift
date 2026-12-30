import Foundation

/// How old the heart rate shown on the Watch is.
///
/// HealthKit's "most recent" value stays the same when the sensor stops
/// delivering, so reading it again every second says nothing new. Each
/// measurement counts once, by its own end time; the number is shown as old
/// after `oldAfter` and not at all after `lostAfter`.
public struct LiveHeartRateFreshness: Equatable, Sendable {
    public enum Age: Equatable, Sendable { case none, current, old, lost }

    public static let oldAfter: TimeInterval = 15
    /// The same limit after which the phone is no longer sent the number.
    public static let lostAfter = WatchHRRelaySchedule.sensorQuietLimit

    public private(set) var newestSampleEnd: Date?
    private var measuredAt: Date?
    private var lastBPM: Double?

    public init() {}

    /// Whether this is a new measurement. A strap sends each value as
    /// it measures it; a wrist value is new when its sample is newer than the last.
    public mutating func observe(bpm: Double, sampleEnd: Date?, isStrap: Bool = false, now: Date) -> Bool {
        guard bpm.isFinite, bpm > 0 else { return false }
        if let sampleEnd {
            if let newestSampleEnd, sampleEnd <= newestSampleEnd { return false }
            newestSampleEnd = sampleEnd
        } else if !isStrap, bpm == lastBPM {
            return false
        }
        measuredAt = min(sampleEnd ?? now, now)
        lastBPM = bpm
        return true
    }

    public func age(now: Date) -> Age {
        guard let measuredAt else { return .none }
        let seconds = now.timeIntervalSince(measuredAt)
        if seconds >= Self.lostAfter { return .lost }
        return seconds >= Self.oldAfter ? .old : .current
    }

    /// When to look again; nil when nothing will change without a new reading.
    public func secondsUntilAgeChanges(now: Date) -> TimeInterval? {
        guard let measuredAt else { return nil }
        let seconds = now.timeIntervalSince(measuredAt)
        switch age(now: now) {
        case .current: return Self.oldAfter - seconds
        case .old: return Self.lostAfter - seconds
        case .none, .lost: return nil
        }
    }
}
