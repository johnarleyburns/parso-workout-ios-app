import CadenceCore
import CadenceWorkoutFeatures
import Foundation

/// Immutable settings values needed by the observation snapshot pipeline.
/// Extracted once on the caller side so no observable settings object crosses
/// into the background cache actor.
public struct HomeObservationSettingsSnapshot: Equatable, Sendable {
    public var goal: TrainingGoal
    public var experience: ExperienceLevel
    public var formula: OneRepMaxFormula
    public var schedule: CoachSchedulePreferences
    public var profile: CoachPreferenceProfile
    public var userAge: Int?
    public var cardioMaximumHROverride: Double?
    public var overrideWeekKey: String?

    public init(goal: TrainingGoal, experience: ExperienceLevel,
                formula: OneRepMaxFormula, schedule: CoachSchedulePreferences,
                profile: CoachPreferenceProfile, userAge: Int?,
                cardioMaximumHROverride: Double?, overrideWeekKey: String?) {
        self.goal = goal
        self.experience = experience
        self.formula = formula
        self.schedule = schedule
        self.profile = profile
        self.userAge = userAge
        self.cardioMaximumHROverride = cardioMaximumHROverride
        self.overrideWeekKey = overrideWeekKey
    }
}

/// Value-only inputs to the stable observation cache fingerprint. The service
/// supplies per-record metadata stamps fetched on a background `ModelContext`.
public struct HomeObservationFingerprintInput: Sendable {
    public var now: Date
    public var settings: HomeObservationSettingsSnapshot
    public var passiveSamples: [PassiveReadinessSample]
    public var sessions: [String]
    public var cardio: [String]
    public var assessments: [String]
    public var readiness: [String]

    public init(now: Date, settings: HomeObservationSettingsSnapshot,
                passiveSamples: [PassiveReadinessSample], sessions: [String],
                cardio: [String], assessments: [String], readiness: [String]) {
        self.now = now
        self.settings = settings
        self.passiveSamples = passiveSamples
        self.sessions = sessions
        self.cardio = cardio
        self.assessments = assessments
        self.readiness = readiness
    }
}

/// Stable, process-independent fingerprint for cached observations. Includes
/// local day/week boundaries, every coaching setting, passive readiness, and
/// content stamps for all history kinds that feed the Coach snapshot.
public enum HomeObservationFingerprint {
    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public static func make(_ input: HomeObservationFingerprintInput) -> String {
        let day = dayKey(for: input.now, calendar: .current)
        let weekStart = WeeklyStats.weekStart(now: input.now)
        let settings = settingsDigest(input.settings)
        let passive = input.passiveSamples
            .map { sample in
                "\(bits(sample.date)):\(bits(sample.hrvSDNN)):\(bits(sample.restingHR)):\(bits(sample.sleepHours))"
            }
            .sorted()
            .joined(separator: ";")
        let components = [
            "v1",
            "day=\(day)",
            "week=\(bits(weekStart))",
            "settings=\(settings)",
            "passive=\(passive)",
            "sessions=" + input.sessions.sorted().joined(separator: ";"),
            "cardio=" + input.cardio.sorted().joined(separator: ";"),
            "assessments=" + input.assessments.sorted().joined(separator: ";"),
            "readiness=" + input.readiness.sorted().joined(separator: ";")
        ]
        return stableHash(components.joined(separator: "|"))
    }

    private struct SettingsDigest: Encodable {
        let goal: String
        let experience: String
        let formula: String
        let restPreference: RestPreference
        let sameDayCardioTiming: SameDayCardioTiming
        let dailyStepTarget: Int
        let desiredSetsPerExercise: Int
        let trackedMuscles: [String]
        let weeklySetsPerMuscleGoal: Int
        let weeklyModerateCardioGoalMinutes: Int
        let weeklyVigorousCardioGoalMinutes: Int
        let weeklyYogaGoalMinutes: Int
        let profile: CoachPreferenceProfile
        let userAge: Int?
        let cardioMaximumHROverride: Double?
        let overrideWeekKey: String?
    }

    private static func settingsDigest(_ settings: HomeObservationSettingsSnapshot) -> String {
        let schedule = settings.schedule
        let digest = SettingsDigest(
            goal: settings.goal.rawValue,
            experience: settings.experience.rawValue,
            formula: settings.formula.rawValue,
            restPreference: schedule.restPreference,
            sameDayCardioTiming: schedule.sameDayCardioTiming,
            dailyStepTarget: schedule.dailyStepTarget,
            desiredSetsPerExercise: schedule.desiredSetsPerExercise,
            trackedMuscles: schedule.trackedMuscleGroups.map(\.rawValue).sorted(),
            weeklySetsPerMuscleGoal: schedule.weeklySetsPerMuscleGoal,
            weeklyModerateCardioGoalMinutes: schedule.weeklyModerateCardioGoalMinutes,
            weeklyVigorousCardioGoalMinutes: schedule.weeklyVigorousCardioGoalMinutes,
            weeklyYogaGoalMinutes: schedule.weeklyYogaGoalMinutes,
            profile: settings.profile,
            userAge: settings.userAge,
            cardioMaximumHROverride: settings.cardioMaximumHROverride,
            overrideWeekKey: settings.overrideWeekKey)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(digest)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    private static func bits(_ date: Date?) -> String {
        guard let date else { return "-" }
        return String(date.timeIntervalSinceReferenceDate.bitPattern)
    }

    private static func bits(_ value: Double?) -> String {
        guard let value else { return "-" }
        return String(value.bitPattern)
    }

    private static func stableHash(_ string: String) -> String {
        var a: UInt64 = 0xcbf29ce484222325
        var b: UInt64 = 0x84222325cbf29ce4
        for byte in string.utf8 {
            a = (a ^ UInt64(byte)) &* 0x100000001b3
            b = (b ^ UInt64(byte)) &* 0x100000001b3
        }
        return hex(a) + hex(b)
    }

    private static func hex(_ value: UInt64) -> String {
        let raw = String(value, radix: 16)
        return String(repeating: "0", count: max(0, 16 - raw.count)) + raw
    }
}

/// Immutable cached observation result. Codable for durable reuse across
/// launches; `fingerprint` is a full content key, not a view identity.
public struct HomeObservationPayload: Codable, Equatable, Sendable {
    public let fingerprint: String
    public let dayKey: String
    public let generatedAt: Date
    public let suggestions: [HomeSuggestion]

    public init(fingerprint: String, dayKey: String, generatedAt: Date,
                suggestions: [HomeSuggestion]) {
        self.fingerprint = fingerprint
        self.dayKey = dayKey
        self.generatedAt = generatedAt
        self.suggestions = suggestions
    }
}

/// Actor-isolated memory + disk cache for observation payloads. All disk I/O
/// happens on this actor's executor, never on the main actor. The bounded
/// multi-entry cache lets a relaunch/tab switch resolve from disk without
/// rebuilding the Coach snapshot when history and settings are unchanged.
public actor HomeObservationCacheStore {
    public static let maxEntries = 8
    private struct Envelope: Codable { var entries: [String: HomeObservationPayload] }

    private let fileURL: URL?
    private var memory: [String: HomeObservationPayload] = [:]
    private var order: [String] = []
    private var memoryLoaded = false

    public init(fileURL: URL?) {
        self.fileURL = fileURL
    }

    public static func defaultFileURL() -> URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory,
                                     in: .userDomainMask,
                                     appropriateFor: nil, create: true)
            .appendingPathComponent("HomeObservations.v1.json")
    }

    public func cached(fingerprint: String) -> HomeObservationPayload? {
        loadIfNeeded()
        return memory[fingerprint]
    }

    public func latest(dayKey: String) -> HomeObservationPayload? {
        loadIfNeeded()
        return memory.values
            .filter { $0.dayKey == dayKey }
            .max { $0.generatedAt < $1.generatedAt }
    }

    public func save(_ payload: HomeObservationPayload) {
        loadIfNeeded()
        memory[payload.fingerprint] = payload
        order.removeAll { $0 == payload.fingerprint }
        order.append(payload.fingerprint)
        while order.count > Self.maxEntries {
            let evicted = order.removeFirst()
            memory.removeValue(forKey: evicted)
        }
        persist()
    }

    private func loadIfNeeded() {
        guard !memoryLoaded else { return }
        memoryLoaded = true
        guard let fileURL,
              let data = try? Data(contentsOf: fileURL),
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
            return
        }
        let sorted = envelope.entries.values.sorted { $0.generatedAt < $1.generatedAt }
        let kept = sorted.suffix(Self.maxEntries)
        for payload in kept {
            memory[payload.fingerprint] = payload
            order.append(payload.fingerprint)
        }
    }

    private func persist() {
        guard let fileURL else { return }
        let envelope = Envelope(entries: memory)
        guard let data = try? JSONEncoder().encode(envelope) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
