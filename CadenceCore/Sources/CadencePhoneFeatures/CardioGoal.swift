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
