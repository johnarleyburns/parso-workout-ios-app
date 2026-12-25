import CadenceCore
import CadenceFeatures
import Foundation

public enum WatchSwimMode: String, CaseIterable, Identifiable, Sendable {
    case lapPool, openWater
    public var id: Self { self }
}

public enum WatchSwimSetup {
    public static func configuration(mode: WatchSwimMode, poolLength: Double) -> WorkoutConfigurationSpec {
        WorkoutConfigurationSpec(kind: .swim, location: mode == .openWater
            ? .openWater : .pool(lapLength: supported(poolLength)))
    }

    /// 25 yards.
    public static let yardPool = 25 * DistanceFormat.metersPerYard
    public static let poolLengths = [25, 50, yardPool]

    /// The pool a stored length stands for; 25 m when it is none of them.
    public static func supported(_ meters: Double) -> Double {
        poolLengths.first { abs($0 - meters) < 0.1 } ?? 25
    }

    /// "25 m", "50 m" or "25 yd".
    public static func poolName(_ meters: Double) -> String {
        DistanceFormat.swimDistance(meters, yards: DistanceFormat.usesYards(poolLengthMeters: meters, unit: .kilometers))
    }

    public static func shouldWaterLock(pending: Bool, running: Bool,
                                       foreground: Bool, supported: Bool) -> Bool {
        pending && running && foreground && supported
    }
}

/// HealthKit's cumulative pool-swimming measurement is the single source of
/// truth. Never add lap/segment events to it: those can describe the same turn.
public struct WatchSwimProgress: Equatable, Sendable {
    public let poolLengthMeters: Double?
    public private(set) var distanceMeters: Double = 0
    public var lapCount: Int? {
        guard let poolLengthMeters else { return nil }
        // A hair of tolerance: 25 yards is not a round number of meters.
        return Int(floor(distanceMeters / poolLengthMeters + 0.001))
    }

    public init(poolLengthMeters: Double?) {
        self.poolLengthMeters = poolLengthMeters.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
    }

    public mutating func update(distanceMeters: Double) {
        guard distanceMeters.isFinite, distanceMeters >= 0 else { return }
        if let poolLengthMeters, distanceMeters / poolLengthMeters >= Double(Int.max) { return }
        self.distanceMeters = max(self.distanceMeters, distanceMeters)
    }
}
