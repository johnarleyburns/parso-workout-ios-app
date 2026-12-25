import Foundation

/// A stretch of a workout that was paused. Offsets are seconds since the start.
public struct CardioPause: Codable, Equatable, Sendable {
    public var start: TimeInterval
    public var end: TimeInterval
    public init(start: TimeInterval, end: TimeInterval) {
        self.start = start
        self.end = end
    }

    public var duration: TimeInterval { max(0, end - start) }
}

/// One lap the person marked. Offsets are seconds since the start.
public struct CardioLap: Codable, Equatable, Sendable {
    public var start: TimeInterval
    public var end: TimeInterval
    /// Time spent moving, without pauses.
    public var activeSeconds: TimeInterval
    public var distanceMeters: Double
    public init(start: TimeInterval, end: TimeInterval, activeSeconds: TimeInterval, distanceMeters: Double) {
        self.start = start
        self.end = end
        self.activeSeconds = activeSeconds
        self.distanceMeters = distanceMeters
    }
}

/// One reading of a bike or running sensor.
public struct CardioSensorPoint: Codable, Equatable, Sendable {
    public var t: TimeInterval
    public var value: Double
    public init(t: TimeInterval, value: Double) {
        self.t = t
        self.value = value
    }
}

/// Which race a workout belongs to, and which leg of it this is.
public struct MultisportLegReference: Codable, Equatable, Sendable {
    public var raceID: UUID
    public var race: MultisportRaceKind
    public var legIndex: Int
    public init(raceID: UUID, race: MultisportRaceKind, legIndex: Int) {
        self.raceID = raceID
        self.race = race
        self.legIndex = legIndex
    }
}

/// The multi-sport workouts the Watch can guide.
public enum MultisportRaceKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case triathlon, duathlon, aquathlon, brick
    public var id: String { rawValue }

    public var legs: [CardioType] {
        switch self {
        case .triathlon: return [.swim, .cycle, .run]
        case .duathlon: return [.run, .cycle, .run]
        case .aquathlon: return [.swim, .run]
        case .brick: return [.cycle, .run]
        }
    }
}

/// Everything a runner, rider or swimmer wants to see beyond the summary row:
/// pauses, laps, sensors, shoes and best efforts. Stored as one additive JSON
/// value on `CardioWorkout`, so older stores and backups keep working.
public struct CardioActivityDetail: Codable, Equatable, Sendable {
    public var pauses: [CardioPause] = []
    public var laps: [CardioLap] = []
    /// Climbing in meters when a device measured it; otherwise it is computed
    /// from the route.
    public var elevationGainMeters: Double?
    /// Moving time a source file states when it has no pause list.
    public var statedMovingSeconds: TimeInterval?
    public var averageCadence: Double?
    public var averagePower: Double?
    public var cadence: [CardioSensorPoint] = []
    public var power: [CardioSensorPoint] = []
    public var poolLengthMeters: Double?
    public var gearID: UUID?
    /// True once someone picked the shoes or bike, or none, by hand.
    public var gearChosen: Bool?
    public var multisport: MultisportLegReference?
    /// Fastest seconds per `BestEffortDistance` raw value. nil means the route
    /// has not been analyzed yet; empty means it holds no such distance.
    public var bestEfforts: [String: TimeInterval]?
    /// The app or file an imported activity came from, for display.
    public var importSource: String?

    public init() {}

    enum CodingKeys: String, CodingKey {
        case pauses, laps, elevationGainMeters, statedMovingSeconds, averageCadence, averagePower
        case cadence, power, poolLengthMeters, gearID, gearChosen, multisport, bestEfforts, importSource
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        pauses = try c.decodeIfPresent([CardioPause].self, forKey: .pauses) ?? []
        laps = try c.decodeIfPresent([CardioLap].self, forKey: .laps) ?? []
        elevationGainMeters = try c.decodeIfPresent(Double.self, forKey: .elevationGainMeters)
        statedMovingSeconds = try c.decodeIfPresent(TimeInterval.self, forKey: .statedMovingSeconds)
        averageCadence = try c.decodeIfPresent(Double.self, forKey: .averageCadence)
        averagePower = try c.decodeIfPresent(Double.self, forKey: .averagePower)
        cadence = try c.decodeIfPresent([CardioSensorPoint].self, forKey: .cadence) ?? []
        power = try c.decodeIfPresent([CardioSensorPoint].self, forKey: .power) ?? []
        poolLengthMeters = try c.decodeIfPresent(Double.self, forKey: .poolLengthMeters)
        gearID = try c.decodeIfPresent(UUID.self, forKey: .gearID)
        gearChosen = try c.decodeIfPresent(Bool.self, forKey: .gearChosen)
        multisport = try c.decodeIfPresent(MultisportLegReference.self, forKey: .multisport)
        bestEfforts = try c.decodeIfPresent([String: TimeInterval].self, forKey: .bestEfforts)
        importSource = try c.decodeIfPresent(String.self, forKey: .importSource)
    }

    public var isEmpty: Bool { self == CardioActivityDetail() }

    public static func decode(_ json: String?) -> CardioActivityDetail {
        guard let data = json?.data(using: .utf8), !data.isEmpty,
              let value = try? JSONDecoder().decode(CardioActivityDetail.self, from: data) else {
            return CardioActivityDetail()
        }
        return value
    }

    /// "" when there is nothing to keep.
    public var json: String {
        guard !isEmpty else { return "" }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    /// Moving time out of `elapsed` wall-clock seconds.
    public func movingSeconds(elapsed: TimeInterval) -> TimeInterval {
        if pauses.isEmpty, let stated = statedMovingSeconds, stated > 0 { return min(stated, elapsed) }
        return max(0, elapsed - CardioPauses.paused(pauses, before: elapsed))
    }
}

public extension CardioWorkout {
    var activityDetail: CardioActivityDetail {
        get { CardioActivityDetail.decode(activityDetailData) }
        set { activityDetailData = newValue.json }
    }

    /// Time spent moving. `duration` stays the wall-clock span.
    var movingDuration: TimeInterval {
        activityDetailData.isEmpty ? duration : activityDetail.movingSeconds(elapsed: duration)
    }
}

public enum CardioPauses {
    /// Paused seconds that fall before `t`.
    public static func paused(_ pauses: [CardioPause], before t: TimeInterval) -> TimeInterval {
        pauses.reduce(0) { $0 + max(0, min($1.end, t) - min($1.start, t)) }
    }

    /// Clean, ordered, non-overlapping pauses inside 0...duration.
    public static func normalized(_ pauses: [CardioPause], duration: TimeInterval) -> [CardioPause] {
        var result: [CardioPause] = []
        for pause in pauses.sorted(by: { $0.start < $1.start }) {
            let start = min(max(0, pause.start), duration), end = min(max(0, pause.end), duration)
            guard end > start else { continue }
            if let last = result.last, start <= last.end {
                result[result.count - 1].end = max(last.end, end)
            } else {
                result.append(CardioPause(start: start, end: end))
            }
        }
        return result
    }
}
