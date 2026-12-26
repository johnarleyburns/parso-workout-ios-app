import Foundation

/// Durable, versioned handoff for a cardio workout completed on Apple Watch.
/// The UUID belongs to the app's workout, not to a particular WCSession
/// delivery, so retries and HealthKit reconciliation can remain idempotent.
public struct WatchCardioCompletion: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public let version: Int
    public let id: UUID
    public let type: CardioType
    public let title: String?
    public let start: Date
    public let end: Date
    public let distanceMeters: Double?
    public let hrSamples: [HRSamplePoint]
    public let avgHeartRate: Double?
    public let maxHeartRate: Double?
    public let gpsEnabled: Bool
    public let swimmingLapCount: Int?
    public let poolLengthMeters: Double?
    /// Additive provenance for a Watch workout started from a scheduled
    /// occurrence. Optional so legacy completions decode unchanged.
    public let scheduledWorkoutID: UUID?
    public let scheduledOccurrenceDayKey: String?
    /// Pauses, laps, sensors and race leg. Additive: older completions have none.
    public let detail: CardioActivityDetail?
    /// The route follows as its own file (`WatchRouteFile`).
    public let hasRoute: Bool?

    public init(id: UUID = UUID(), type: CardioType, title: String? = nil,
                start: Date, end: Date, distanceMeters: Double? = nil,
                hrSamples: [HRSamplePoint] = [], avgHeartRate: Double? = nil,
                maxHeartRate: Double? = nil, gpsEnabled: Bool = false,
                swimmingLapCount: Int? = nil, poolLengthMeters: Double? = nil,
                scheduledWorkoutID: UUID? = nil,
                scheduledOccurrenceDayKey: String? = nil,
                detail: CardioActivityDetail? = nil, hasRoute: Bool? = nil,
                version: Int = currentVersion) {
        self.version = version; self.id = id; self.type = type; self.title = title
        self.start = start; self.end = end
        self.distanceMeters = gpsEnabled || type == .swim ? distanceMeters : nil
        self.swimmingLapCount = type == .swim ? swimmingLapCount : nil
        self.poolLengthMeters = type == .swim ? poolLengthMeters : nil
        self.scheduledWorkoutID = scheduledWorkoutID
        self.scheduledOccurrenceDayKey = scheduledOccurrenceDayKey
        self.detail = detail; self.hasRoute = hasRoute
        self.hrSamples = hrSamples; self.avgHeartRate = avgHeartRate
        self.maxHeartRate = maxHeartRate; self.gpsEnabled = gpsEnabled
    }

    /// Time moving; older Watch builds sent no pauses, so theirs is the whole span.
    public var movingSeconds: TimeInterval {
        let elapsed = end.timeIntervalSince(start)
        return detail?.movingSeconds(elapsed: elapsed) ?? elapsed
    }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    /// WatchConnectivity refuses messages near 64 KB. A few hours of heart rate
    /// is more than that, so long workouts travel as a file.
    public static let largestMessage = 40_000
    public static let fileMetadataKey = "cardioCompletionFile"

    public static func decode(_ data: Data) throws -> Self {
        let value = try JSONDecoder().decode(Self.self, from: data)
        guard value.version == currentVersion else { throw DecodeError.unsupportedVersion(value.version) }
        return value
    }

    public enum DecodeError: Error, Equatable { case unsupportedVersion(Int) }

    public var ingestedWorkout: IngestedWorkout {
        IngestedWorkout(id: id, type: type, start: start, end: end,
                        distanceMeters: distanceMeters,
                        avgHeartRate: avgHeartRate, maxHeartRate: maxHeartRate,
                        source: .watch, hrSamples: hrSamples,
                        importedKind: importedKind)
    }

    private var importedKind: ImportedWorkoutKind? {
        switch type {
        case .run: return .running
        case .walk: return .walking
        case .cycle: return .cycling
        case .swim: return .swimming
        case .rowing: return .rowing
        case .hiit: return .hiit
        case .boxing: return .boxing
        case .elliptical, .stairClimber, .dance: return .other
        case .other: return .other
        }
    }
}
