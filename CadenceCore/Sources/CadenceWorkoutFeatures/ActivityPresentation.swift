import CadenceCore
import CadenceFeatures
import Foundation

/// The figures an activity page opens with, in the order that sport is read.
public struct ActivityMetric: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
        case distance, movingTime, elapsedTime, rate, climb, averageHR, maximumHR, cadence, power, laps
    }
    public let kind: Kind
    public let value: String
    public var id: Kind { kind }
}

public struct ActivityFigures: Equatable, Sendable {
    public var type: CardioType
    public var distanceMeters: Double?
    public var movingSeconds: TimeInterval
    public var elapsedSeconds: TimeInterval
    public var climbMeters: Double?
    public var descentMeters: Double?
    public var averageHR: Double?
    public var maximumHR: Double?
    public var cadence: Double?
    public var power: Double?
    public var laps: Int?
    public var targetLaps: Int?
    public var poolLengthMeters: Double?

    public init(type: CardioType, distanceMeters: Double?, movingSeconds: TimeInterval, elapsedSeconds: TimeInterval,
                climbMeters: Double? = nil, descentMeters: Double? = nil, averageHR: Double? = nil, maximumHR: Double? = nil,
                cadence: Double? = nil, power: Double? = nil, laps: Int? = nil, targetLaps: Int? = nil,
                poolLengthMeters: Double? = nil) {
        self.type = type
        self.distanceMeters = distanceMeters
        self.movingSeconds = movingSeconds
        self.elapsedSeconds = elapsedSeconds
        self.climbMeters = climbMeters
        self.descentMeters = descentMeters
        self.averageHR = averageHR
        self.maximumHR = maximumHR
        self.cadence = cadence
        self.power = power
        self.laps = laps
        self.targetLaps = targetLaps
        self.poolLengthMeters = poolLengthMeters
    }

    public init(workout: CardioWorkout, climbMeters: Double? = nil, descentMeters: Double? = nil) {
        let detail = workout.activityDetail
        self.init(type: workout.typeValue, distanceMeters: workout.distance,
                  movingSeconds: workout.movingDuration, elapsedSeconds: workout.duration,
                  climbMeters: detail.elevationGainMeters ?? climbMeters, descentMeters: descentMeters,
                  averageHR: workout.avgHeartRate, maximumHR: workout.maxHeartRate,
                  cadence: detail.averageCadence, power: detail.averagePower,
                  laps: workout.laps, targetLaps: workout.targetLaps, poolLengthMeters: detail.poolLengthMeters)
    }

    var secondsPerKilometer: Double? {
        distanceMeters.flatMap { CardioMath.paceSecPerKm(distanceMeters: $0, seconds: movingSeconds) }
    }
}

public enum ActivityPresentation {
    public static func metrics(_ f: ActivityFigures, unit: DistanceUnitPreference) -> [ActivityMetric] {
        var result: [ActivityMetric] = []
        func add(_ kind: ActivityMetric.Kind, _ value: String?) {
            if let value { result.append(ActivityMetric(kind: kind, value: value)) }
        }
        add(.distance, f.distanceMeters.flatMap { $0 > 0 ? distance($0, f, unit: unit) : nil })
        add(.movingTime, Format.duration(f.movingSeconds))
        add(.rate, rate(f, unit: unit))
        // Only worth a tile when the workout really stood still for a while.
        if f.elapsedSeconds - f.movingSeconds >= 5 { add(.elapsedTime, Format.duration(f.elapsedSeconds)) }
        add(.climb, f.climbMeters.map { ElevationChange(gain: $0, loss: f.descentMeters).text(unit: unit) })
        add(.laps, f.laps.map { laps in f.targetLaps.map { "\(laps)/\($0)" } ?? "\(laps)" })
        add(.averageHR, f.averageHR.map { Format.heartRate($0) })
        add(.maximumHR, f.maximumHR.map { Format.heartRate($0) })
        add(.cadence, f.cadence.map { "\(Int($0.rounded())) rpm" })
        add(.power, f.power.map { "\(Int($0.rounded())) W" })
        return result
    }

    private static func distance(_ meters: Double, _ f: ActivityFigures, unit: DistanceUnitPreference) -> String {
        guard f.type == .swim else { return DistanceFormat.distance(meters, unit: unit) }
        return DistanceFormat.swimDistance(
            meters, yards: DistanceFormat.usesYards(poolLengthMeters: f.poolLengthMeters, unit: unit))
    }

    private static func rate(_ f: ActivityFigures, unit: DistanceUnitPreference) -> String? {
        guard let pace = f.secondsPerKilometer else { return nil }
        return DistanceFormat.rate(secPerKm: pace, type: f.type, unit: unit, poolLengthMeters: f.poolLengthMeters)
    }

    /// Bar length for a split, 0...1: the fastest is full width.
    public static func barFraction(_ split: RouteSplit, fastest: Double) -> Double {
        guard let pace = split.secondsPerKilometer, pace > 0, fastest > 0 else { return 0 }
        return min(1, max(0.15, fastest / pace))
    }

    /// The quickest full split; a short last stretch can be misleadingly fast.
    public static func fastestPace(_ splits: [RouteSplit]) -> Double {
        let full = splits.filter { !$0.isPartial }
        return (full.isEmpty ? splits : full).compactMap(\.secondsPerKilometer).min() ?? 0
    }

    /// "1", "2", … and "0.4" for the rest of the route.
    public static func splitLabel(_ split: RouteSplit, unit: DistanceUnitPreference) -> String {
        split.isPartial ? String(format: "%.2f", split.distanceMeters / DistanceFormat.unitMeters(unit)) : "\(split.index)"
    }

    /// "+12 ft", "−3 ft", or nil when the split was flat.
    public static func climbLabel(_ meters: Double, unit: DistanceUnitPreference) -> String? {
        guard abs(meters) >= 1 else { return nil }
        return (meters > 0 ? "+" : "−") + DistanceFormat.elevation(abs(meters), unit: unit)
    }

    public static func bestEffortName(_ distance: BestEffortDistance) -> String {
        switch distance {
        case .oneKilometer: return String(localized: "1 km", bundle: FeatureLocalization.bundle)
        case .oneMile: return String(localized: "1 mile", bundle: FeatureLocalization.bundle)
        case .fiveKilometers: return String(localized: "5 km", bundle: FeatureLocalization.bundle)
        case .tenKilometers: return String(localized: "10 km", bundle: FeatureLocalization.bundle)
        case .halfMarathon: return String(localized: "Half marathon", bundle: FeatureLocalization.bundle)
        case .marathon: return String(localized: "Marathon", bundle: FeatureLocalization.bundle)
        }
    }
}
