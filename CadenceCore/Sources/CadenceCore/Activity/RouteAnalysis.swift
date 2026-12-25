import Foundation

/// One finished kilometer, mile or remainder of a route.
public struct RouteSplit: Equatable, Sendable, Identifiable {
    public let index: Int
    public let distanceMeters: Double
    /// Moving time for this split.
    public let seconds: TimeInterval
    public let elevationChangeMeters: Double
    public let averageHeartRate: Double?
    /// The last split is usually shorter than a full unit.
    public let isPartial: Bool
    public var id: Int { index }
    public var secondsPerKilometer: Double? {
        distanceMeters > 0 ? seconds / (distanceMeters / 1000) : nil
    }
}

/// A point of a pace or elevation chart.
public struct RouteChartPoint: Equatable, Sendable, Identifiable {
    public let distanceMeters: Double
    public let value: Double
    public var id: Double { distanceMeters }
}

/// The distances runners compare themselves over.
public enum BestEffortDistance: String, CaseIterable, Codable, Sendable, Identifiable {
    case oneKilometer = "1k", oneMile = "mile", fiveKilometers = "5k", tenKilometers = "10k"
    case halfMarathon = "half", marathon
    public var id: String { rawValue }
    public var meters: Double {
        switch self {
        case .oneKilometer: return 1_000
        case .oneMile: return DistanceFormat.metersPerMile
        case .fiveKilometers: return 5_000
        case .tenKilometers: return 10_000
        case .halfMarathon: return 21_097.5
        case .marathon: return 42_195
        }
    }
}

/// Everything derived from a recorded route: splits, climbing, charts and best
/// efforts. Pauses never count as moving time or as distance.
public struct RouteAnalysis: Sendable {
    private struct Point: Sendable {
        var active: TimeInterval
        var distance: Double
        var elevation: Double
    }

    private let points: [Point]
    private let heartRate: [(active: TimeInterval, bpm: Double)]
    public let distanceMeters: Double
    public let elevationGainMeters: Double
    public let hasElevation: Bool

    /// `statedDistance` is the distance the workout is known by (the Watch's own
    /// measurement, say). The route is scaled to it so splits add up to the
    /// total on screen; a very different figure is ignored.
    public init(route: [LocationFix], pauses: [CardioPause] = [], heartRate: [HRSamplePoint] = [],
                statedDistance: Double? = nil) {
        let ordered = route.sorted { $0.t < $1.t }
        var raw: [Point] = []
        raw.reserveCapacity(ordered.count)
        let elevations = Self.smoothed(ordered.map(\.elevation))
        var total = 0.0
        for i in ordered.indices {
            let fix = ordered[i]
            if i > 0 {
                let previous = ordered[i - 1]
                let paused = pauses.contains { $0.start >= previous.t - 1 && $0.end <= fix.t + 1 && $0.duration > 0 }
                if !paused {
                    total += GeoMath.distance(lat1: previous.lat, lon1: previous.lon, lat2: fix.lat, lon2: fix.lon)
                }
            }
            let active = max(0, fix.t - CardioPauses.paused(pauses, before: fix.t))
            raw.append(Point(active: active, distance: total, elevation: elevations[i]))
        }
        if let statedDistance, statedDistance > 0, total > 0, (0.8...1.25).contains(statedDistance / total) {
            let scale = statedDistance / total
            for i in raw.indices { raw[i].distance *= scale }
            total = statedDistance
        }
        points = raw
        distanceMeters = total
        self.heartRate = heartRate.map { ($0.t - CardioPauses.paused(pauses, before: $0.t), $0.bpm) }
        hasElevation = ordered.contains { $0.elevation != 0 }
        elevationGainMeters = hasElevation ? Self.gain(elevations) : 0
    }

    public var isEmpty: Bool { points.count < 2 || distanceMeters <= 0 }

    // MARK: Splits

    public func splits(every length: Double) -> [RouteSplit] {
        guard !isEmpty, length > 0 else { return [] }
        var result: [RouteSplit] = []
        var from = (active: points[0].active, elevation: points[0].elevation)
        var boundary = length
        func add(_ to: (active: TimeInterval, elevation: Double), meters: Double, partial: Bool) {
            result.append(RouteSplit(index: result.count + 1, distanceMeters: meters,
                                     seconds: max(0, to.active - from.active),
                                     elevationChangeMeters: to.elevation - from.elevation,
                                     averageHeartRate: averageHeartRate(from: from.active, to: to.active),
                                     isPartial: partial))
            from = to
        }
        for i in 1..<points.count {
            while points[i].distance >= boundary {
                add(interpolate(at: boundary, between: i - 1, and: i), meters: length, partial: false)
                boundary += length
            }
        }
        let rest = distanceMeters - (boundary - length)
        // A few meters past the last marker is not a split.
        if rest >= length * 0.02, let last = points.last {
            add((last.active, last.elevation), meters: rest, partial: true)
        }
        return result
    }

    private func interpolate(at distance: Double, between a: Int, and b: Int) -> (active: TimeInterval, elevation: Double) {
        let p = points[a], q = points[b]
        let fraction = q.distance > p.distance ? (distance - p.distance) / (q.distance - p.distance) : 1
        return (p.active + (q.active - p.active) * fraction, p.elevation + (q.elevation - p.elevation) * fraction)
    }

    private func averageHeartRate(from: TimeInterval, to: TimeInterval) -> Double? {
        let values = heartRate.filter { $0.active >= from && $0.active <= to && $0.bpm > 0 }.map(\.bpm)
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    // MARK: Best efforts

    /// The fastest moving time over `meters` anywhere in the route.
    public func bestEffort(meters: Double) -> TimeInterval? {
        guard !isEmpty, distanceMeters >= meters else { return nil }
        var best: TimeInterval?
        var start = 0
        for end in 1..<points.count {
            while start + 1 < end, points[end].distance - points[start + 1].distance >= meters { start += 1 }
            guard points[end].distance - points[start].distance >= meters else { continue }
            let from = interpolate(at: points[end].distance - meters, between: start, and: start + 1)
            let seconds = points[end].active - from.active
            if seconds > 0, seconds < best ?? .infinity { best = seconds }
        }
        return best
    }

    public func bestEfforts() -> [String: TimeInterval] {
        var result: [String: TimeInterval] = [:]
        for distance in BestEffortDistance.allCases {
            if let seconds = bestEffort(meters: distance.meters) { result[distance.rawValue] = seconds }
        }
        return result
    }

    // MARK: Charts

    /// Seconds per kilometer along the route, averaged over even stretches.
    public func paceChart(count: Int = 60) -> [RouteChartPoint] {
        chart(count: count) { from, to, meters in
            let seconds = to.active - from.active
            guard seconds > 0, meters > 0 else { return nil }
            return seconds / (meters / 1000)
        }
    }

    public func elevationChart(count: Int = 80) -> [RouteChartPoint] {
        guard hasElevation else { return [] }
        return chart(count: count) { _, to, _ in to.elevation }
    }

    private func chart(count: Int, value: ((active: TimeInterval, elevation: Double),
                                           (active: TimeInterval, elevation: Double), Double) -> Double?) -> [RouteChartPoint] {
        // Shorter stretches than this only show GPS noise.
        guard !isEmpty else { return [] }
        let buckets = max(1, min(count, Int(distanceMeters / 50)))
        let length = distanceMeters / Double(buckets)
        var result: [RouteChartPoint] = []
        var from = (active: points[0].active, elevation: points[0].elevation)
        var next = 1
        for i in 1..<points.count {
            while next <= buckets, points[i].distance >= Double(next) * length - 0.0001 {
                let to = interpolate(at: Double(next) * length, between: i - 1, and: i)
                if let v = value(from, to, length) {
                    result.append(RouteChartPoint(distanceMeters: Double(next) * length, value: v))
                }
                from = to
                next += 1
            }
        }
        return result
    }

    // MARK: Elevation

    /// GPS height is noisy; a short moving average removes most of it.
    static func smoothed(_ values: [Double], radius: Int = 4) -> [Double] {
        guard values.count > 2 else { return values }
        var prefix = [0.0]
        for value in values { prefix.append(prefix[prefix.count - 1] + value) }
        return values.indices.map { i in
            let low = max(0, i - radius), high = min(values.count - 1, i + radius)
            return (prefix[high + 1] - prefix[low]) / Double(high - low + 1)
        }
    }

    /// Climbing counts only once it exceeds the noise.
    static func gain(_ values: [Double], threshold: Double = 2) -> Double {
        guard var low = values.first else { return 0 }
        var high = low, total = 0.0
        for value in values {
            if value > high {
                high = value
            } else if high - value >= threshold {
                if high - low >= threshold { total += high - low }
                low = value
                high = value
            } else if value < low {
                low = value
                high = value
            }
        }
        if high - low >= threshold { total += high - low }
        return total
    }

    // MARK: Privacy

    /// The route without the first and last `meters`, so a shared run does not
    /// show where someone lives. Too short a route returns nothing.
    public static func trimmed(_ route: [LocationFix], hiding meters: Double) -> [LocationFix] {
        let ordered = route.sorted { $0.t < $1.t }
        guard meters > 0, let first = ordered.first, let last = ordered.last else { return ordered }
        func far(_ fix: LocationFix, from home: LocationFix) -> Bool {
            GeoMath.distance(lat1: fix.lat, lon1: fix.lon, lat2: home.lat, lon2: home.lon) > meters
        }
        // A loop passes home again, so every point near either end is hidden.
        guard let start = ordered.firstIndex(where: { far($0, from: first) }),
              let end = ordered.lastIndex(where: { far($0, from: last) }), start < end else { return [] }
        return ordered[start...end].filter { far($0, from: first) && far($0, from: last) }
    }
}

public extension CardioWorkout {
    var routeFixes: [LocationFix] {
        orderedRouteSamples.map { LocationFix(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) }
    }

    func routeAnalysis() -> RouteAnalysis {
        RouteAnalysis(route: routeFixes, pauses: activityDetail.pauses,
                      heartRate: orderedHRSamples.map { HRSamplePoint(t: $0.t, bpm: $0.bpm) },
                      statedDistance: distance)
    }
}
