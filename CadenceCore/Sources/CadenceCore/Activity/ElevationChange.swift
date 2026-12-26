import Foundation

/// Meters climbed and descended along a route.
public struct ElevationChange: Codable, Equatable, Sendable {
    public var gain: Double
    /// Nil when a source only states the climb.
    public var loss: Double?

    public init(gain: Double, loss: Double? = nil) {
        self.gain = gain
        self.loss = loss
    }

    /// "↑ 45 ft  ↓ 40 ft". A flat route says 0, so it is clear height was recorded.
    public func text(unit: DistanceUnitPreference) -> String {
        "↑ " + DistanceFormat.elevation(gain, unit: unit)
            + (loss.map { "  ↓ " + DistanceFormat.elevation($0, unit: unit) } ?? "")
    }

    /// Nil when no point has a height.
    public static func along(_ route: [LocationFix]) -> ElevationChange? {
        guard let heights = heights(route) else { return nil }
        let smooth = RouteAnalysis.smoothed(heights)
        return ElevationChange(gain: RouteAnalysis.gain(smooth), loss: RouteAnalysis.gain(smooth.map { -$0 }))
    }

    /// GPS often finds the height after the position, and says 0 until then.
    /// Such points take the nearest known height instead of adding a mountain.
    static func heights(_ route: [LocationFix]) -> [Double]? {
        guard var known = route.first(where: { $0.elevation != 0 })?.elevation else { return nil }
        return route.map { fix in
            if fix.elevation != 0 { known = fix.elevation }
            return known
        }
    }
}

extension RouteTrackBuilder {
    /// The climb and descent so far.
    public var elevation: ElevationChange? { ElevationChange.along(fixes) }
}
