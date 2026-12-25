import Foundation

/// Turns raw location updates into a route and a distance a runner can trust.
///
/// Raw GPS drifts while someone stands still, jumps when the signal bounces off
/// buildings, and starts with a stale cached position. Adding every step up
/// makes a run too long. This keeps only plausible points, measures from the
/// last point that counted, and never counts movement during a pause.
public struct RouteTrackBuilder: Codable, Equatable, Sendable {
    /// Points less certain than this are ignored (Apple's advice for routes).
    public static let maximumInaccuracy = 50.0
    /// Shorter moves are treated as drift and wait for the next point.
    public static let minimumStep = 3.0
    /// Below this measured speed the person is standing still.
    public static let standingSpeed = 0.3

    public private(set) var fixes: [LocationFix] = []
    public private(set) var distanceMeters: Double = 0
    public private(set) var isPaused = false
    public private(set) var pauses: [CardioPause] = []
    private var pauseStart: TimeInterval?
    /// The next accepted point starts a new stretch, adding no distance.
    private var startsNewStretch = true
    /// Distance at each kept fix, for current pace and laps.
    private var cumulative: [Double] = []
    private let maximumSpeed: Double

    public init(type: CardioType = .run) {
        maximumSpeed = Self.maximumSpeed(for: type)
    }

    /// Faster than anyone can go in that sport, in meters per second.
    static func maximumSpeed(for type: CardioType) -> Double {
        switch type {
        case .run, .walk: return 12.5
        case .cycle: return 35
        case .rowing: return 9
        case .swim: return 4
        default: return 35
        }
    }

    /// Adds a location update. `speed` is the receiver's own measurement in
    /// meters per second, or nil when it has none. Returns whether it was kept.
    @discardableResult
    public mutating func add(_ fix: LocationFix, speed: Double? = nil) -> Bool {
        guard !isPaused, fix.t >= 0, fix.horizontalAccuracy >= 0,
              fix.horizontalAccuracy <= Self.maximumInaccuracy,
              fix.lat.isFinite, fix.lon.isFinite, abs(fix.lat) <= 90, abs(fix.lon) <= 180 else { return false }
        guard let last = fixes.last else { return append(fix, step: 0) }
        guard fix.t > last.t else { return false }
        if startsNewStretch { return append(fix, step: 0) }
        let step = GeoMath.distance(lat1: last.lat, lon1: last.lon, lat2: fix.lat, lon2: fix.lon)
        guard step / (fix.t - last.t) <= maximumSpeed else { return false }
        guard step >= Self.minimumStep else { return false }
        // Standing still, a drifting position is not movement.
        if let speed, speed >= 0, speed < Self.standingSpeed, step < fix.horizontalAccuracy { return false }
        return append(fix, step: step)
    }

    private mutating func append(_ fix: LocationFix, step: Double) -> Bool {
        fixes.append(fix)
        distanceMeters += step
        cumulative.append(distanceMeters)
        startsNewStretch = false
        return true
    }

    public mutating func pause(at t: TimeInterval) {
        guard !isPaused else { return }
        isPaused = true
        pauseStart = max(0, t)
        // An automatic pause is dated back to when movement stopped.
        while let last = fixes.last, last.t > t, fixes.count > 1 {
            fixes.removeLast()
            cumulative.removeLast()
        }
        distanceMeters = cumulative.last ?? 0
    }

    public mutating func resume(at t: TimeInterval) {
        guard isPaused else { return }
        isPaused = false
        startsNewStretch = true
        if let start = pauseStart, t > start { pauses.append(CardioPause(start: start, end: t)) }
        pauseStart = nil
    }

    /// Closes an open pause so the saved workout knows about it.
    public func finishedPauses(at t: TimeInterval) -> [CardioPause] {
        guard let start = pauseStart, t > start else { return pauses }
        return pauses + [CardioPause(start: start, end: t)]
    }

    /// Seconds per kilometer over the last `window` seconds of movement; nil
    /// until there is enough to be steady, or once the person has stopped.
    public func currentPace(at t: TimeInterval, window: TimeInterval = 30) -> Double? {
        guard !isPaused, let last = fixes.last, t - last.t < 10 else { return nil }
        let stretchStart = pauses.last?.end ?? 0
        let from = max(last.t - window, stretchStart)
        guard let first = fixes.firstIndex(where: { $0.t >= from }), first < fixes.count - 1 else { return nil }
        let meters = distanceMeters - cumulative[first], seconds = last.t - fixes[first].t
        guard meters >= 15, seconds >= 5 else { return nil }
        return seconds / (meters / 1000)
    }
}
