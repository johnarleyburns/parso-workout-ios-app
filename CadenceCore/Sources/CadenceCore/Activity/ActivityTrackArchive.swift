import Foundation

/// The route and heart rate of one imported activity in one compact value.
public struct ActivityTrackArchive: Codable, Equatable, Sendable {
    private var routeT: [Float] = []
    private var lat: [Double] = []
    private var lon: [Double] = []
    private var elevation: [Float] = []
    private var hrT: [Float] = []
    private var bpm: [Float] = []

    public init(_ activity: ExportCardio) {
        self.init(route: (activity.routeSamples ?? []).map { LocationFix(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) },
                  heartRate: (activity.hrSamples ?? []).map { HRSamplePoint(t: $0.t, bpm: $0.bpm) })
    }

    public init(route: [LocationFix], heartRate: [HRSamplePoint]) {
        routeT = route.map { Float($0.t) }
        lat = route.map(\.lat)
        lon = route.map(\.lon)
        elevation = route.map { Float($0.elevation) }
        hrT = heartRate.map { Float($0.t) }
        bpm = heartRate.map { Float($0.bpm) }
    }

    public var route: [LocationFix] {
        (0..<min(routeT.count, lat.count, lon.count, elevation.count)).map {
            LocationFix(t: Double(routeT[$0]), lat: lat[$0], lon: lon[$0], elevation: Double(elevation[$0]))
        }
    }

    public var heartRate: [HRSamplePoint] {
        (0..<min(hrT.count, bpm.count)).map { HRSamplePoint(t: Double(hrT[$0]), bpm: Double(bpm[$0])) }
    }

    public func encoded() -> Data? {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try? encoder.encode(self)
    }

    public static func decode(_ data: Data?) -> ActivityTrackArchive? {
        data.flatMap { try? PropertyListDecoder().decode(ActivityTrackArchive.self, from: $0) }
    }
}

public extension CardioWorkout {
    /// The route in time order, wherever it is stored.
    var routeFixes: [LocationFix] {
        let rows = orderedRouteSamples
        if rows.isEmpty, let archive = ActivityTrackArchive.decode(trackArchive) { return archive.route }
        return rows.map { LocationFix(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) }
    }

    /// Heart rate in time order, wherever it is stored.
    var heartRatePoints: [HRSamplePoint] {
        let rows = orderedHRSamples
        if rows.isEmpty, let archive = ActivityTrackArchive.decode(trackArchive) { return archive.heartRate }
        return rows.map { HRSamplePoint(t: $0.t, bpm: $0.bpm) }
    }

    func routeAnalysis() -> RouteAnalysis {
        RouteAnalysis(route: routeFixes, pauses: activityDetail.pauses, heartRate: heartRatePoints,
                      statedDistance: distance)
    }
}

/// Whether two records describe the same outing. The same run often arrives
/// twice: once through Apple Health and once in a file with its map.
public enum ActivityMatch {
    public static func isSame(type: CardioType, start: Date, end: Date,
                              otherType: CardioType, otherStart: Date, otherEnd: Date) -> Bool {
        guard type == otherType || type == .other || otherType == .other else { return false }
        guard abs(start.timeIntervalSince(otherStart)) <= 300 else { return false }
        let overlap = min(end, otherEnd).timeIntervalSince(max(start, otherStart))
        let shorter = min(end.timeIntervalSince(start), otherEnd.timeIntervalSince(otherStart))
        return shorter > 0 && overlap >= shorter * 0.7
    }
}
