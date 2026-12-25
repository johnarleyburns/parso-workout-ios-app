import CadenceCore
import CadenceFeatures
import Foundation

/// The distances offered before a run, walk or ride.
public struct CardioGoalPreset: Equatable, Sendable, Identifiable {
    public let title: String
    public let meters: Double
    public var id: Double { meters }

    public static func all(for type: CardioType, unit: DistanceUnitPreference) -> [CardioGoalPreset] {
        let bundle = FeatureLocalization.bundle
        let unitMeters = DistanceFormat.unitMeters(unit)
        func whole(_ count: Int) -> CardioGoalPreset {
            CardioGoalPreset(title: "\(count) \(unit.abbreviation)", meters: Double(count) * unitMeters)
        }
        if type == .cycle {
            return (unit == .miles ? [5, 10, 15, 20, 25, 50, 75, 100] : [10, 20, 30, 40, 60, 80, 100, 160]).map(whole)
        }
        let fiveAndTen = [CardioGoalPreset(title: String(localized: "5K", bundle: bundle), meters: 5_000),
                          CardioGoalPreset(title: String(localized: "10K", bundle: bundle), meters: 10_000)]
        let races = [CardioGoalPreset(title: String(localized: "Half marathon", bundle: bundle), meters: 21_097.5),
                     CardioGoalPreset(title: String(localized: "Marathon", bundle: bundle), meters: 42_195)]
        let others = type == .run
            ? (unit == .miles ? [1, 2, 5, 10, 20] : [1, 3, 15, 30]).map(whole)
            : (unit == .miles ? [1, 2, 3, 5] : [1, 2, 3, 8]).map(whole)
        return (others + fiveAndTen + (type == .run ? races : [])).sorted { $0.meters < $1.meters }
    }

    /// The name of a goal, preset or custom.
    public static func title(meters: Double, type: CardioType, unit: DistanceUnitPreference) -> String {
        all(for: type, unit: unit).first { abs($0.meters - meters) < 1 }?.title
            ?? DistanceFormat.distance(meters, unit: unit)
    }
}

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

/// A route light enough to redraw every second, however long the workout is.
public enum LiveRoute {
    public static func points(_ fixes: [LocationFix], limit: Int = 400) -> [LocationFix] {
        guard fixes.count > limit, limit > 1 else { return fixes }
        // The stride only changes when the route doubles, so the line stays still.
        var stride = 1
        while fixes.count / stride >= limit { stride *= 2 }
        var kept = Swift.stride(from: 0, to: fixes.count, by: stride).map { fixes[$0] }
        if (fixes.count - 1) % stride != 0 { kept.append(fixes[fixes.count - 1]) }
        return kept
    }

    /// The part of the map on screen, in degrees.
    public struct Frame: Equatable, Sendable {
        public let latitude: Double
        public let longitude: Double
        public let latitudeSpan: Double
        public let longitudeSpan: Double

        func comfortablyContains(_ fix: LocationFix) -> Bool {
            abs(fix.lat - latitude) <= latitudeSpan * 0.42 && abs(fix.lon - longitude) <= longitudeSpan * 0.42
        }
    }

    /// A frame around the whole route. The current one is kept until the runner
    /// nears its edge, so the map holds still instead of drifting every second.
    public static func frame(around fixes: [LocationFix], current: Frame?) -> Frame? {
        guard let last = fixes.last else { return current }
        if let current, current.comfortablyContains(last) { return current }
        var (south, north, west, east) = (last.lat, last.lat, last.lon, last.lon)
        for fix in fixes {
            south = min(south, fix.lat); north = max(north, fix.lat)
            west = min(west, fix.lon); east = max(east, fix.lon)
        }
        let latitude = (south + north) / 2
        let shrink = max(0.05, cos(latitude * .pi / 180))
        // At least about 600 m across, with room to grow into.
        let height = max((north - south) * 1.6, 0.0055)
        let width = max((east - west) * 1.6, 0.0055 / shrink)
        return Frame(latitude: latitude, longitude: (west + east) / 2, latitudeSpan: height, longitudeSpan: width)
    }
}
