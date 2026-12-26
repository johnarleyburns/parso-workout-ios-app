import CadenceFeatures
import Foundation
import CadenceCore

public struct WeightIncrement {
    /// Plate-sized shortcuts shown in the single watch adjustment picker.
    public let plateOptions: [Double]
    public let crownDetent: Double
    public let range: ClosedRange<Double>

    public init(unit: MeasurementUnitPreference) {
        switch unit {
        case .pounds:
            self.plateOptions = [45, 35, 25, 10, 5, 2.5]
            self.range = 0...650
        case .kilograms:
            self.plateOptions = [45, 35, 25, 10, 5, 2.5]
            self.range = 0...300
        }
        // The crown is the precision input, independent of the selected plate
        // shortcut. A tenth permits arbitrary practical decimal stack weights
        // such as 12.5 or 17.7 instead of locking entry to 2.5-unit steps.
        self.crownDetent = 0.1
    }

    /// Signed chip label, e.g. "-2.5" / "+2.5" / "+5". Trims a trailing ".0".
    public func chipLabel(_ value: Double) -> String {
        let mag = abs(value)
        let magStr = mag == mag.rounded() ? String(format: "%.0f", mag)
                                          : String(format: "%.1f", mag)
        return (value < 0 ? "-" : "+") + magStr
    }

    public static func unitDefault(locale: Locale = .current) -> MeasurementUnitPreference {
        locale.measurementSystem == .us ? .pounds : .kilograms
    }
}

public enum WatchSync {
    /// Phone-side performer identity carried in rich Watch strength starts.
    public typealias PerformerReference = WatchPlanPayload.PerformerReference

    public enum Key {
        public static let command = "command"
        public static let requestSettingsSync = "request_settings_sync"
        /// Reserved for the Watch set-default snapshot contract; not yet sent or consumed.
        public static let setDefaultSnapshot = "set_default_snapshot"
        public static let contextUpdatedAt = "watchSync.contextUpdatedAt"

        public static let unit = "settings.unit"
        public static let distanceUnit = "settings.distanceUnit"
        public static let intervalColorBlind = "settings.intervalColorBlind"
        public static let restSeconds = "settings.restSeconds"
        public static let warmupMinutes = "settings.warmupMinutes"
        public static let cooldownMinutes = "settings.cooldownMinutes"
        public static let workoutSounds = "settings.workoutSounds"
        public static let spokenCues = "settings.spokenCues"
        public static let showStrengthEffort = "settings.showStrengthEffort"
        /// Last interval protocol chosen under any cardio type (phone → Watch).
        public static let intervalProtocolID = "settings.lastIntervalProtocolID"
        public static let recentPartners = "partners.recent"
        public static let customExercises = "exercises.custom"
        public static let customRoutines = "routines.custom"
        /// JSON `Data` of the phone-resolved `CardioIntensityProfile`; absent/malformed = unavailable.
        public static let cardioIntensityProfile = "cardio.intensityProfile"

        public static let todayPlanSessions = "todayPlan.sessions"
        public static let todayPlanUpdatedAt = "todayPlan.updatedAt"
        /// Workouts designed on the iPhone and sent to the Watch ("Send Workout to Watch").
        public static let sentWorkouts = "sentWorkouts.sessions"

        /// Separate JSON `Data` payload of `WatchCoachSuggestionEnvelope`; never a Codable object.
        public static let coachSuggestionSnapshot = "coachSuggestion.snapshot"
        public static let coachSuggestionSnapshotUpdatedAt = "coachSuggestion.updatedAt"

        /// Separate JSON `Data` payload of `WatchCardioSuggestionEnvelope`.
        public static let cardioSuggestionSnapshot = "cardioSuggestion.snapshot"
        public static let cardioSuggestionSnapshotUpdatedAt = "cardioSuggestion.updatedAt"

        /// JSON `Data` of `WatchSingleExerciseSuggestionContext`; persisted on the Watch, not yet used by any UI.
        public static let singleExerciseSuggestionContext = "suggestion.singleExerciseContext"

        /// Metadata for the phone-built 12-week Watch mirror. The mirror itself
        /// travels as a file transfer; these small keys let the Watch detect a
        /// newer revision and request a resend if the file was missed.
        public static let mesocycleMirrorRevision = "mesocycle.revision"
        public static let mesocycleMirrorGeneratedAt = "mesocycle.generatedAt"

        public static let weekSets = "week.sets"
        public static let weekSetsMinimum = "week.setsMinimum"
        public static let weekSetsTarget = "week.setsTarget"
        public static let weekCardioMinutes = "week.cardioMinutes"
        public static let weekCardioTargetMinutes = "week.cardioTargetMinutes"
        public static let weekYogaMinutes = "week.yogaMinutes"
        public static let weekYogaTargetMinutes = "week.yogaTargetMinutes"
        public static let weekUpdatedAt = "week.updatedAt"
        public static let weekMuscleSets = "week.muscleSets"
        public static let weekMuscleTargets = "week.muscleTargets"

        /// Watch Quick Talk (decision D-W2): the watch sends a ≤10 s clip; the iPhone transcribes it
        /// with SpeechAnalyzer and replies with the text (or an error code). Audio is not kept.
    }

    /// Property-list-safe snapshot of a user-created exercise sent from the
    /// phone to the watch. The watch has its own local SwiftData store, so
    /// The store cannot be relied on for the low-latency picker path.
    public struct CustomExercise: Equatable, Sendable {
        public var id: UUID
        public var name: String
        public var category: String?
        public var equipment: String?
        public var mechanics: String?
        public var force: String?
        public var primaryMuscles: [String]
        public var secondaryMuscles: [String]
        public var searchKeywords: [String]
        public var isLateral: Bool
        public var updatedAt: Date

        public init(id: UUID, name: String, category: String? = nil,
                    equipment: String? = nil, mechanics: String? = nil,
                    force: String? = nil, primaryMuscles: [String] = [],
                    secondaryMuscles: [String] = [], searchKeywords: [String] = [],
                    isLateral: Bool = false, updatedAt: Date = Date()) {
            self.id = id; self.name = name; self.category = category
            self.equipment = equipment; self.mechanics = mechanics; self.force = force
            self.primaryMuscles = primaryMuscles; self.secondaryMuscles = secondaryMuscles
            self.searchKeywords = searchKeywords; self.isLateral = isLateral
            self.updatedAt = updatedAt
        }

        public init(exercise: Exercise) {
            self.init(id: exercise.id, name: exercise.name, category: exercise.category,
                      equipment: exercise.equipment, mechanics: exercise.mechanics,
                      force: exercise.force, primaryMuscles: exercise.primaryMuscles,
                      secondaryMuscles: exercise.secondaryMuscles,
                      searchKeywords: exercise.searchKeywords, isLateral: exercise.isLateral,
                      updatedAt: exercise.updatedAt)
        }

        public var propertyList: [String: Any] {
            var result: [String: Any] = [
                "id": id.uuidString, "name": name, "primaryMuscles": primaryMuscles,
                "secondaryMuscles": secondaryMuscles, "searchKeywords": searchKeywords,
                "isLateral": isLateral, "updatedAt": updatedAt
            ]
            if let category { result["category"] = category }
            if let equipment { result["equipment"] = equipment }
            if let mechanics { result["mechanics"] = mechanics }
            if let force { result["force"] = force }
            return result
        }

        public init?(propertyList: [String: Any]) {
            guard let rawID = propertyList["id"] as? String, let id = UUID(uuidString: rawID),
                  let name = propertyList["name"] as? String else { return nil }
            self.init(id: id, name: name, category: propertyList["category"] as? String,
                      equipment: propertyList["equipment"] as? String,
                      mechanics: propertyList["mechanics"] as? String,
                      force: propertyList["force"] as? String,
                      primaryMuscles: propertyList["primaryMuscles"] as? [String] ?? [],
                      secondaryMuscles: propertyList["secondaryMuscles"] as? [String] ?? [],
                      searchKeywords: propertyList["searchKeywords"] as? [String] ?? [],
                      isLateral: propertyList["isLateral"] as? Bool ?? false,
                      updatedAt: propertyList["updatedAt"] as? Date ?? Date())
        }
    }

    public static func customExercisesContext(_ exercises: [Exercise]) -> [[String: Any]] {
        exercises.filter(\.isCustom).map { CustomExercise(exercise: $0).propertyList }
    }

    /// Property-list-safe snapshot of one phone-authored custom routine sent
    /// to the Watch so the Watch Routines list can include it.
    public struct CustomRoutine: Equatable, Sendable {
        public var id: UUID
        public var name: String
        public var exerciseCount: Int
        public var payloadData: Data
        public var payloadVersion: Int
        public var updatedAt: Date

        public init(id: UUID, name: String, exerciseCount: Int, payloadData: Data,
                    payloadVersion: Int = CadenceCore.CustomRoutinePayload.currentVersion,
                    updatedAt: Date = Date()) {
            self.id = id
            self.name = name
            self.exerciseCount = exerciseCount
            self.payloadData = payloadData
            self.payloadVersion = payloadVersion
            self.updatedAt = updatedAt
        }

        public var propertyList: [String: Any] {
            [
                "id": id.uuidString,
                "name": name,
                "exerciseCount": exerciseCount,
                "payloadData": payloadData,
                "payloadVersion": payloadVersion,
                "updatedAt": updatedAt,
            ]
        }

        public init?(propertyList: [String: Any]) {
            guard let rawID = propertyList["id"] as? String,
                  let id = UUID(uuidString: rawID),
                  let name = propertyList["name"] as? String,
                  let payloadData = propertyList["payloadData"] as? Data else {
                return nil
            }
            self.init(id: id,
                      name: name,
                      exerciseCount: propertyList["exerciseCount"] as? Int ?? 0,
                      payloadData: payloadData,
                      payloadVersion: propertyList["payloadVersion"] as? Int
                          ?? CadenceCore.CustomRoutinePayload.currentVersion,
                      updatedAt: propertyList["updatedAt"] as? Date ?? Date())
        }
    }

    public struct TodayPlan: Equatable, Sendable {
        public struct Session: Equatable, Sendable, Identifiable {
            public enum Kind: String, Equatable, Sendable {
                case strength
                case cardio
                case rest
            }

            public var id: String
            public var kind: Kind
            public var label: String
            public var exerciseNames: [String]
            public var repLadder: [Int]
            public var cardioType: String?
            public var durationMinutes: Int?
            public var zone: Int?
            /// Rich, versioned plan data. Legacy fields above remain populated
            /// so an older Watch can still launch the workout.
            public var planPayload: WatchPlanPayload?
            /// Watch redesign T1/T3: the coach's advice for the day ("Consider a lighter session…")
            /// and the citations behind it, shown with "The science ›" on the watch (HARD RULE).
            public var adviceNote: String?
            public var adviceCitationIDs: [String]
            /// True when this row is the optional/companion modality rather than the coach's primary pick.
            /// Additive; absent in older contexts, where it defaults to false.
            public var isCompanionRecommendation: Bool = false
            /// True when this row came from a user-created schedule occurrence
            /// instead of a coach suggestion. Additive; absent defaults to false.
            public var isUserScheduled: Bool = false
            /// Schedule provenance for user-scheduled rows; nil for coach rows.
            public var scheduledWorkoutID: UUID?
            /// Original local day key of the scheduled occurrence (survives moves).
            public var occurrenceDayKey: String?

            public init(id: String, kind: Kind, label: String,
                        exerciseNames: [String] = [], repLadder: [Int] = [],
                        cardioType: String? = nil, durationMinutes: Int? = nil,
                        zone: Int? = nil, planPayload: WatchPlanPayload? = nil,
                        adviceNote: String? = nil, adviceCitationIDs: [String] = [],
                        isCompanionRecommendation: Bool = false,
                        isUserScheduled: Bool = false,
                        scheduledWorkoutID: UUID? = nil,
                        occurrenceDayKey: String? = nil) {
                self.isCompanionRecommendation = isCompanionRecommendation
                self.isUserScheduled = isUserScheduled
                self.scheduledWorkoutID = scheduledWorkoutID
                self.occurrenceDayKey = occurrenceDayKey
                self.id = id
                self.kind = kind
                self.label = label
                self.exerciseNames = exerciseNames
                self.repLadder = repLadder
                self.cardioType = cardioType
                self.durationMinutes = durationMinutes
                self.zone = zone
                self.planPayload = planPayload
                self.adviceNote = adviceNote
                self.adviceCitationIDs = adviceNote == nil ? [] : adviceCitationIDs
            }

            /// The citations behind `WeeklyPlan`'s advice notes: hard-day streaks and rest days
            /// (`meeusenOvertraining2013`) and readiness-driven recovery (`sawMonitoring2016`).
            public static let adviceCitations = ["meeusenOvertraining2013", "sawMonitoring2016"]

            public var isStrength: Bool { kind == .strength }
            public var isRest: Bool { kind == .rest }
        }

        public var sessions: [Session]
        public var updatedAt: Date

        public init(sessions: [Session] = [], updatedAt: Date = Date()) {
            self.sessions = sessions
            self.updatedAt = updatedAt
        }

        public var isRestDay: Bool {
            !sessions.isEmpty && sessions.allSatisfy(\.isRest)
        }

        public var strengthSessions: [Session] {
            sessions.filter(\.isStrength)
        }

        public static func from(day: WeeklyPlan.DayOutline?, updatedAt: Date = Date()) -> TodayPlan {
            guard let day else { return TodayPlan(sessions: [], updatedAt: updatedAt) }
            let sessions = day.sessions.enumerated().map { idx, session -> Session in
                if session.kind == .strength {
                    let exercises = session.exercises?.map(\.name) ?? []
                    let ladder = session.exercises?.first?.repLadder ?? []
                    return Session(
                        id: session.id.isEmpty ? "strength-\(idx)" : session.id,
                        kind: .strength,
                        label: session.label.isEmpty ? "Strength" : session.label,
                        exerciseNames: exercises,
                        repLadder: ladder,
                        adviceNote: session.adviceNote,
                        adviceCitationIDs: Session.adviceCitations
                    )
                }
                if session.kind == .rest || session.isRest {
                    return Session(
                        id: session.id.isEmpty ? "rest-\(idx)" : session.id,
                        kind: .rest,
                        label: session.label.isEmpty ? "Rest" : session.label,
                        adviceNote: session.adviceNote,
                        adviceCitationIDs: Session.adviceCitations
                    )
                }
                return Session(
                    id: session.id.isEmpty ? "cardio-\(idx)" : session.id,
                    kind: .cardio,
                    label: session.label,
                    cardioType: cardioTypeHint(for: session),
                    durationMinutes: session.cardioDurationMinutes,
                    zone: session.cardioZone,
                    planPayload: nil,
                    adviceNote: session.adviceNote,
                    adviceCitationIDs: Session.adviceCitations
                )
            }
            return TodayPlan(sessions: sessions, updatedAt: updatedAt)
        }

        public static func contextDict(_ plan: TodayPlan) -> [String: Any] {
            [
                Key.todayPlanUpdatedAt: plan.updatedAt,
                Key.todayPlanSessions: rows(plan.sessions),
            ]
        }

        /// Property-list rows for sessions; shared by the Today plan and phone-sent workouts.
        public static func rows(_ sessions: [Session]) -> [[String: Any]] {
            sessions.map { session -> [String: Any] in
                    var dict: [String: Any] = [
                        "id": session.id,
                        "kind": session.kind.rawValue,
                        "label": session.label,
                        "exerciseNames": session.exerciseNames,
                        "repLadder": session.repLadder,
                    ]
                    if let cardioType = session.cardioType { dict["cardioType"] = cardioType }
                    if let duration = session.durationMinutes { dict["durationMinutes"] = duration }
                    if let zone = session.zone { dict["zone"] = zone }
                    if let advice = session.adviceNote {
                        dict["adviceNote"] = advice
                        dict["adviceCitationIDs"] = session.adviceCitationIDs
                    }
                    if session.isCompanionRecommendation { dict["isCompanionRecommendation"] = true }
                    if session.isUserScheduled { dict["isUserScheduled"] = true }
                    if let scheduledWorkoutID = session.scheduledWorkoutID {
                        dict["scheduledWorkoutID"] = scheduledWorkoutID.uuidString
                    }
                    if let occurrenceDayKey = session.occurrenceDayKey {
                        dict["occurrenceDayKey"] = occurrenceDayKey
                    }
                    if let payload = session.planPayload {
                        let propertyList = payload.propertyList
                        if !propertyList.isEmpty { dict[WatchPlanPayload.transportKey] = propertyList }
                    }
                    return dict
            }
        }

        public static func from(context: [String: Any]) -> TodayPlan? {
            guard let rows = context[Key.todayPlanSessions] as? [[String: Any]] else { return nil }
            let sessions = sessions(fromRows: rows)
            let updatedAt = (context[Key.todayPlanUpdatedAt] as? Date) ?? Date()
            return TodayPlan(sessions: sessions, updatedAt: updatedAt)
        }

        public static func sessions(fromRows rows: [[String: Any]]) -> [Session] {
            rows.compactMap { row -> Session? in
                guard let id = row["id"] as? String,
                      let rawKind = row["kind"] as? String,
                      let kind = Session.Kind(rawValue: rawKind),
                      let label = row["label"] as? String else { return nil }
                return Session(
                    id: id,
                    kind: kind,
                    label: label,
                    exerciseNames: row["exerciseNames"] as? [String] ?? [],
                    repLadder: row["repLadder"] as? [Int] ?? [],
                    cardioType: row["cardioType"] as? String,
                    durationMinutes: row["durationMinutes"] as? Int,
                    zone: row["zone"] as? Int,
                    planPayload: (row[WatchPlanPayload.transportKey] as? [String: Any]).flatMap(WatchPlanPayload.init(propertyList:)),
                    adviceNote: row["adviceNote"] as? String,
                    adviceCitationIDs: row["adviceCitationIDs"] as? [String] ?? [],
                    isCompanionRecommendation: row["isCompanionRecommendation"] as? Bool ?? false,
                    isUserScheduled: row["isUserScheduled"] as? Bool ?? false,
                    scheduledWorkoutID: (row["scheduledWorkoutID"] as? String).flatMap(UUID.init(uuidString:)),
                    occurrenceDayKey: row["occurrenceDayKey"] as? String
                )
            }
        }

        private static func cardioTypeHint(for session: PlannedSession) -> String {
            let lower = session.label.lowercased()
            if lower.contains("box") { return "boxing" }
            if lower.contains("row") { return "rowing" }
            if lower.contains("swim") { return "swim" }
            if lower.contains("cycle") || lower.contains("bike") { return "cycle" }
            if lower.contains("walk") { return "walk" }
            if lower.contains("run") { return "run" }
            if session.kind == .vo2Intervals || lower.contains("interval") { return "hiit" }
            if lower.hasPrefix("dance") { return "dance" }
            return "other"
        }
    }

    public enum Status: Equatable, Sendable {
        case idle
        case syncing(Date)
        case synced(Date)
        case failed(String, Date?)

        public var isInProgress: Bool {
            if case .syncing = self { return true }
            return false
        }

        public var isFailure: Bool {
            if case .failed = self { return true }
            return false
        }

        public var toastText: String? {
            switch self {
            case .idle: return nil
            case .syncing: return {
                #if os(Linux)
                "Syncing to Watch"
                #else
                String(localized: "Syncing to Watch", bundle: FeatureLocalization.bundle)
                #endif
            }()
            case .synced: return {
                #if os(Linux)
                "Watch synced"
                #else
                String(localized: "Watch synced", bundle: FeatureLocalization.bundle)
                #endif
            }()
            case .failed(let message, _):
                return message.isEmpty ? {
                    #if os(Linux)
                    "Watch sync failed"
                    #else
                    String(localized: "Watch sync failed", bundle: FeatureLocalization.bundle)
                    #endif
                }() : {
                    #if os(Linux)
                    "Watch sync failed: \(message)"
                    #else
                    String(localized: "Watch sync failed: \(message)", bundle: FeatureLocalization.bundle)
                    #endif
                }()
            }
        }

        public func settingsText(lastSyncAt: Date?) -> String {
            switch self {
            case .syncing:
                return "Syncing..."
            case .synced(let date):
                return "Synced \(Self.relativeText(for: date))"
            case .failed(let message, _):
                return message.isEmpty ? "Failed" : message
            case .idle:
                guard let lastSyncAt else { return "Never synced" }
                return "Synced \(Self.relativeText(for: lastSyncAt))"
            }
        }

        public static func lastSyncText(_ date: Date?) -> String {
            guard let date else { return "Never" }
            return date.formatted(date: .abbreviated, time: .shortened)
        }

        private static func relativeText(for date: Date, now: Date = Date()) -> String {
            let seconds = max(0, Int(now.timeIntervalSince(date)))
            if seconds < 5 { return "just now" }
            if seconds < 60 { return "\(seconds)s ago" }
            let minutes = seconds / 60
            if minutes < 60 { return "\(minutes)m ago" }
            return date.formatted(date: .abbreviated, time: .shortened)
        }
    }

    public struct Preferences: Equatable, Sendable {
        public var unit: MeasurementUnitPreference
        public var distanceUnit: DistanceUnitPreference
        public var intervalColorBlind: Bool
        public var restSeconds: Int
        public var warmupMinutes: Int
        public var cooldownMinutes: Int
        public var workoutSounds: Bool
        public var spokenCues: Bool
        public var showStrengthEffort: Bool
        public var recentPartnerNames: [String]
        public var cardioIntensityProfile: CardioIntensityProfile?
        public var intervalProtocolID: String?

        public init(unit: MeasurementUnitPreference = .kilograms,
                    distanceUnit: DistanceUnitPreference = .kilometers,
                    intervalColorBlind: Bool = false,
                    restSeconds: Int = 90,
                    warmupMinutes: Int = 5,
                    cooldownMinutes: Int = 5,
                    workoutSounds: Bool = true,
                    spokenCues: Bool = false,
                    showStrengthEffort: Bool = false,
                    recentPartnerNames: [String] = [],
                    cardioIntensityProfile: CardioIntensityProfile? = nil,
                    intervalProtocolID: String? = nil) {
            self.cardioIntensityProfile = cardioIntensityProfile
            self.intervalProtocolID = intervalProtocolID
            self.unit = unit
            self.distanceUnit = distanceUnit
            self.intervalColorBlind = intervalColorBlind
            self.restSeconds = restSeconds
            self.warmupMinutes = warmupMinutes
            self.cooldownMinutes = cooldownMinutes
            self.workoutSounds = workoutSounds
            self.spokenCues = spokenCues
            self.showStrengthEffort = showStrengthEffort
            self.recentPartnerNames = recentPartnerNames
        }

        public static func contextDict(_ prefs: Preferences) -> [String: Any] {
            var dict: [String: Any] = [
                Key.unit: prefs.unit.rawValue,
                Key.distanceUnit: prefs.distanceUnit.rawValue,
                Key.intervalColorBlind: prefs.intervalColorBlind,
                Key.restSeconds: prefs.restSeconds,
                Key.warmupMinutes: prefs.warmupMinutes,
                Key.cooldownMinutes: prefs.cooldownMinutes,
                Key.workoutSounds: prefs.workoutSounds,
                Key.spokenCues: prefs.spokenCues,
                Key.showStrengthEffort: prefs.showStrengthEffort,
            ]
            if !prefs.recentPartnerNames.isEmpty {
                dict[Key.recentPartners] = prefs.recentPartnerNames
            }
            if let protocolID = prefs.intervalProtocolID {
                dict[Key.intervalProtocolID] = protocolID
            }
            if let profile = prefs.cardioIntensityProfile,
               let data = CardioIntensityProfileProvider.encode(profile) {
                dict[Key.cardioIntensityProfile] = data
            }
            return dict
        }

        public static func contextDict(_ prefs: Preferences, updatedAt: Date) -> [String: Any] {
            var dict = contextDict(prefs)
            dict[Key.contextUpdatedAt] = updatedAt
            return dict
        }

        public func applying(context: [String: Any]) -> Preferences {
            var copy = self
            if let raw = context[Key.unit] as? String,
               let u = MeasurementUnitPreference(rawValue: raw) {
                copy.unit = u
            }
            if let raw = context[Key.distanceUnit] as? String,
               let du = DistanceUnitPreference(rawValue: raw) {
                copy.distanceUnit = du
            }
            if let cb = context[Key.intervalColorBlind] as? Bool {
                copy.intervalColorBlind = cb
            }
            if let rs = context[Key.restSeconds] as? Int {
                copy.restSeconds = rs
            }
            if let wm = context[Key.warmupMinutes] as? Int {
                copy.warmupMinutes = wm
            }
            if let cm = context[Key.cooldownMinutes] as? Int {
                copy.cooldownMinutes = cm
            }
            if let sounds = context[Key.workoutSounds] as? Bool {
                copy.workoutSounds = sounds
            }
            if let spoken = context[Key.spokenCues] as? Bool {
                copy.spokenCues = spoken
            }
            if let showEffort = context[Key.showStrengthEffort] as? Bool {
                copy.showStrengthEffort = showEffort
            }
            if let id = context[Key.intervalProtocolID] as? String {
                // Ignore an unknown/retired protocol rather than carrying an id
                // the Watch picker cannot resolve.
                copy.intervalProtocolID = IntervalProtocolCatalog.contains(id: id) ? id : nil
            }
            if let names = context[Key.recentPartners] as? [String] {
                copy.recentPartnerNames = names
            }
            // Absent or malformed data keeps whatever valid profile we already had.
            if let data = context[Key.cardioIntensityProfile] as? Data,
               let profile = CardioIntensityProfileProvider.decode(data) {
                copy.cardioIntensityProfile = profile
            }
            return copy
        }
    }

    /// Parsed WatchConnectivity payload. Property-list decoding can include a
    /// full plan and a custom-exercise catalog, so callers should build this on
    /// a utility task and only apply the resulting value on the UI actor.
    public struct IncomingContext: Equatable, Sendable {
        public let preferences: Preferences
        public let todayPlan: TodayPlan?
        public let customExercises: [CustomExercise]?
        public let customRoutines: [CustomRoutine]?
        public let updatedAt: Date
        public let weekSummary: WeekSummary?
        /// Workouts sent from the iPhone; nil when the context carries no such key.
        public let sentWorkouts: [TodayPlan.Session]?
        /// Decoded off the main actor. `.absent` in a handshake snapshot means the phone removed it.
        public let coachSuggestion: WatchCoachSuggestionPayload
        /// Phone cardio history; `.absent` (older phone) means keep the Watch's cache.
        public let cardioHistory: CardioHistoryPayload
        /// Phone set-default history; nil when absent, malformed, or an unsupported version.
        public let setDefaultSnapshot: WatchSetDefaultSnapshot?
        /// Phone suggestion context; nil when absent, malformed, or an unsupported version.
        public let singleExerciseSuggestionContext: WatchSingleExerciseSuggestionContext?

        public init(preferences: Preferences, todayPlan: TodayPlan?,
                    customExercises: [CustomExercise]?, updatedAt: Date,
                    customRoutines: [CustomRoutine]? = nil,
                    weekSummary: WeekSummary? = nil,
                    sentWorkouts: [TodayPlan.Session]? = nil,
                    coachSuggestion: WatchCoachSuggestionPayload = .absent,
                    cardioHistory: CardioHistoryPayload = .absent,
                    setDefaultSnapshot: WatchSetDefaultSnapshot? = nil,
                    singleExerciseSuggestionContext: WatchSingleExerciseSuggestionContext? = nil) {
            self.singleExerciseSuggestionContext = singleExerciseSuggestionContext
            self.cardioHistory = cardioHistory
            self.setDefaultSnapshot = setDefaultSnapshot
            self.sentWorkouts = sentWorkouts
            self.coachSuggestion = coachSuggestion
            self.preferences = preferences
            self.todayPlan = todayPlan
            self.customExercises = customExercises
            self.customRoutines = customRoutines
            self.updatedAt = updatedAt
            self.weekSummary = weekSummary
        }

        public static func from(context: [String: Any],
                                applyingTo base: Preferences) -> IncomingContext {
            let customExercises: [CustomExercise]?
            if let rows = context[Key.customExercises] as? [[String: Any]] {
                customExercises = rows.compactMap(CustomExercise.init(propertyList:))
            } else {
                customExercises = nil
            }
            let customRoutines: [CustomRoutine]?
            if let rows = context[Key.customRoutines] as? [[String: Any]] {
                customRoutines = rows.compactMap(CustomRoutine.init(propertyList:))
            } else {
                customRoutines = nil
            }
            return IncomingContext(
                preferences: base.applying(context: context),
                todayPlan: TodayPlan.from(context: context),
                customExercises: customExercises,
                updatedAt: (context[Key.contextUpdatedAt] as? Date) ?? Date(),
                customRoutines: customRoutines,
                weekSummary: WeekSummary.from(context: context),
                sentWorkouts: context[Key.sentWorkouts] == nil ? nil : WatchSentWorkouts.sessions(from: context),
                coachSuggestion: WatchCoachSuggestionPayload(context: context),
                cardioHistory: CardioHistoryPayload(context: context),
                setDefaultSnapshot: (context[Key.setDefaultSnapshot] as? [String: Any])
                    .flatMap(WatchSetDefaultSnapshot.init(propertyList:)),
                singleExerciseSuggestionContext: (context[Key.singleExerciseSuggestionContext] as? Data)
                    .flatMap(WatchSingleExerciseSuggestionContext.decodePayload))
        }
    }

    /// This week's strength sets and cardio minutes, computed by the iPhone from the full
    /// training log (the Watch only holds its own sessions) and shown on the Watch's This Week page.
    public struct WeekSummary: Equatable, Sendable {
        public var sets: Double
        public var setsMinimum: Double
        public var setsTarget: Double
        public var cardioMinutes: Double
        /// The user's moderate-equivalent weekly cardio goal. Additive; older
        /// payloads omit it and fall back to the 300-minute guideline target.
        public var cardioTargetMinutes: Double
        /// Yoga practice minutes and goal. Additive; older payloads omit them.
        public var yogaMinutes: Double
        public var yogaTargetMinutes: Double
        public var updatedAt: Date
        /// Per-muscle credited sets for the current week, keyed by
        /// `MuscleGroup.rawValue`. Additive; older Watch/phone payloads simply
        /// omit it and the Watch shows a neutral muscle list.
        public var muscleSets: [String: Double]
        public var muscleTargets: [String: Double]

        public init(sets: Double, setsMinimum: Double, setsTarget: Double,
                    cardioMinutes: Double,
                    cardioTargetMinutes: Double = 300,
                    yogaMinutes: Double = 0,
                    yogaTargetMinutes: Double = 150,
                    updatedAt: Date,
                    muscleSets: [String: Double] = [:],
                    muscleTargets: [String: Double] = [:]) {
            self.sets = max(0, sets)
            self.setsMinimum = max(0, setsMinimum)
            self.setsTarget = max(0, setsTarget)
            self.cardioMinutes = max(0, cardioMinutes)
            self.cardioTargetMinutes = max(0, cardioTargetMinutes)
            self.yogaMinutes = max(0, yogaMinutes)
            self.yogaTargetMinutes = max(0, yogaTargetMinutes)
            self.updatedAt = updatedAt
            self.muscleSets = muscleSets
            self.muscleTargets = muscleTargets
        }

        public static func contextDict(_ summary: WeekSummary) -> [String: Any] {
            [Key.weekSets: summary.sets,
             Key.weekSetsMinimum: summary.setsMinimum,
             Key.weekSetsTarget: summary.setsTarget,
             Key.weekCardioMinutes: summary.cardioMinutes,
             Key.weekCardioTargetMinutes: summary.cardioTargetMinutes,
             Key.weekYogaMinutes: summary.yogaMinutes,
             Key.weekYogaTargetMinutes: summary.yogaTargetMinutes,
             Key.weekUpdatedAt: summary.updatedAt,
             Key.weekMuscleSets: summary.muscleSets,
             Key.weekMuscleTargets: summary.muscleTargets]
        }

        public static func from(context: [String: Any]) -> WeekSummary? {
            func number(_ key: String) -> Double? { (context[key] as? NSNumber)?.doubleValue }
            func doubles(_ key: String) -> [String: Double] {
                guard let raw = context[key] as? [String: Any] else { return [:] }
                return raw.reduce(into: [:]) { result, entry in
                    if let value = entry.value as? NSNumber {
                        result[entry.key] = value.doubleValue
                    } else if let value = entry.value as? Double {
                        result[entry.key] = value
                    }
                }
            }
            guard let sets = number(Key.weekSets),
                  let cardio = number(Key.weekCardioMinutes) else { return nil }
            return WeekSummary(
                sets: sets,
                setsMinimum: number(Key.weekSetsMinimum) ?? 0,
                setsTarget: number(Key.weekSetsTarget) ?? 0,
                cardioMinutes: cardio,
                cardioTargetMinutes: number(Key.weekCardioTargetMinutes) ?? 300,
                yogaMinutes: number(Key.weekYogaMinutes) ?? 0,
                yogaTargetMinutes: number(Key.weekYogaTargetMinutes) ?? 150,
                updatedAt: (context[Key.weekUpdatedAt] as? Date) ?? Date(),
                muscleSets: doubles(Key.weekMuscleSets),
                muscleTargets: doubles(Key.weekMuscleTargets))
        }
    }

    public static func requestSettingsSyncMessage() -> [String: Any] {
        [Key.command: Key.requestSettingsSync]
    }
}
