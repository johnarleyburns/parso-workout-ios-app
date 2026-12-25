import Foundation

// MARK: - Portable export DTOs (FR-6.2)
//
// A version-stamped, Codable snapshot of the user's strength + cardio data so
// they can leave with everything they own. Weights are canonical kg.

public struct CadenceExport: Codable, Equatable, Sendable {
    public var version: Int
    public var exportedAt: Date
    public var sessions: [ExportSession]
    public var cardio: [ExportCardio]
    public var assessments: [ExportAssessment]
    public var exercises: [ExportExercise]
    public var suggestionExclusions: [ExportSuggestionExclusion]
    public var coachPreferences: ExportCoachPreferences?
    /// All app/user preferences (settings + schedule) so a fresh install round-trips
    /// completely (v4). nil for legacy exports.
    public var preferences: ExportPreferences?
    /// v8 native-store archive. The existing top-level arrays remain readable
    /// by older clients; this additive archive preserves every SwiftData model
    /// and scalar that the convenience DTOs do not expose.
    public var nativeDatabase: ExportNativeDatabase?

    public init(version: Int = CadenceExport.currentVersion,
                exportedAt: Date = Date(),
                sessions: [ExportSession],
                cardio: [ExportCardio] = [],
                assessments: [ExportAssessment] = [],
                exercises: [ExportExercise] = [],
                suggestionExclusions: [ExportSuggestionExclusion] = [],
                coachPreferences: ExportCoachPreferences? = nil,
                preferences: ExportPreferences? = nil,
                nativeDatabase: ExportNativeDatabase? = nil) {
        self.version = version
        self.exportedAt = exportedAt
        self.sessions = sessions
        self.cardio = cardio
        self.assessments = assessments
        self.exercises = exercises
        self.suggestionExclusions = suggestionExclusions
        self.coachPreferences = coachPreferences
        self.preferences = preferences
        self.nativeDatabase = nativeDatabase
    }

    enum CodingKeys: String, CodingKey {
        case version, exportedAt, sessions, cardio, assessments, exercises,
             suggestionExclusions, coachPreferences, preferences, nativeDatabase
    }

    // Custom decode so older exports (v1–v4) that lack `exercises`/
    // `preferences` still decode cleanly.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        exportedAt = try c.decode(Date.self, forKey: .exportedAt)
        sessions = try c.decodeIfPresent([ExportSession].self, forKey: .sessions) ?? []
        cardio = try c.decodeIfPresent([ExportCardio].self, forKey: .cardio) ?? []
        assessments = try c.decodeIfPresent([ExportAssessment].self, forKey: .assessments) ?? []
        exercises = try c.decodeIfPresent([ExportExercise].self, forKey: .exercises) ?? []
        suggestionExclusions = try c.decodeIfPresent([ExportSuggestionExclusion].self,
                                                     forKey: .suggestionExclusions) ?? []
        coachPreferences = try c.decodeIfPresent(ExportCoachPreferences.self, forKey: .coachPreferences)
        preferences = try c.decodeIfPresent(ExportPreferences.self, forKey: .preferences)
        nativeDatabase = try c.decodeIfPresent(ExportNativeDatabase.self, forKey: .nativeDatabase)
    }

    /// v5 adds full custom exercise catalog export (primary/secondary muscles,
    /// category, equipment, etc.) — a fully lossless round-trip.
    /// v6 adds the free-exercise-db++ annotation on exported exercises: muscle
    /// roles, volume eligibility, classification and movement patterns. Every new
    /// field is optional, so a v1–v5 file still imports exactly as it always did.
    /// v7 adds personal automatic-suggestion exclusions. v8 adds an additive
    /// native-store archive so every model and scalar survives a new-device
    /// restore, including partner roster, plans, schedules and readiness.
    /// v9 carries owner-authored exercise photos and custom Yoga poses in that
    /// archive; all new fields are optional for older files.
    public static let currentVersion = 9
}

public struct ExportSuggestionExclusion: Codable, Equatable, Sendable {
    public var exerciseKey: String
    public var exerciseName: String
    public var reasonRaw: String

    public init(exerciseKey: String, exerciseName: String, reasonRaw: String) {
        self.exerciseKey = exerciseKey
        self.exerciseName = exerciseName
        self.reasonRaw = reasonRaw
    }
}

public struct ExportExercise: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var category: String?
    public var primaryMuscles: [String]
    public var secondaryMuscles: [String]
    public var equipment: String?
    public var isLateral: Bool
    public var mechanics: String?
    public var force: String?
    public var level: String?
    public var instructions: [String]
    public var defaultBarWeightKg: Double
    public var loadAccountingMode: String?
    // v6 (free-exercise-db++ annotation). All optional: an older file decodes them
    // as nil and imports exactly as before.
    public var directMuscles: [String]?
    public var indirectMuscles: [String]?
    public var stabilizerMuscles: [String]?
    public var trainingTypes: [String]?
    public var modalities: [String]?
    public var sportContexts: [String]?
    public var movementPatternIDs: [String]?
    public var volumeEligible: Bool?
    public var annotationConfidence: String?
    public var sourceExerciseID: String?
    /// v9 owner photos. Optional so every older export still decodes unchanged.
    public var customPhotoData: [Data]?

    public init(id: UUID, name: String, category: String? = nil,
                primaryMuscles: [String] = [], secondaryMuscles: [String] = [],
                equipment: String? = nil, isLateral: Bool = false,
                mechanics: String? = nil, force: String? = nil,
                level: String? = nil, instructions: [String] = [],
                defaultBarWeightKg: Double = 0, loadAccountingMode: String? = nil,
                directMuscles: [String]? = nil, indirectMuscles: [String]? = nil,
                stabilizerMuscles: [String]? = nil, trainingTypes: [String]? = nil,
                modalities: [String]? = nil, sportContexts: [String]? = nil,
                movementPatternIDs: [String]? = nil, volumeEligible: Bool? = nil,
                annotationConfidence: String? = nil, sourceExerciseID: String? = nil,
                customPhotoData: [Data]? = nil) {
        self.id = id; self.name = name; self.category = category
        self.primaryMuscles = primaryMuscles; self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment; self.isLateral = isLateral
        self.mechanics = mechanics; self.force = force
        self.level = level; self.instructions = instructions
        self.defaultBarWeightKg = defaultBarWeightKg; self.loadAccountingMode = loadAccountingMode
        self.directMuscles = directMuscles; self.indirectMuscles = indirectMuscles
        self.stabilizerMuscles = stabilizerMuscles; self.trainingTypes = trainingTypes
        self.modalities = modalities; self.sportContexts = sportContexts
        self.movementPatternIDs = movementPatternIDs; self.volumeEligible = volumeEligible
        self.annotationConfidence = annotationConfidence
        self.sourceExerciseID = sourceExerciseID
        self.customPhotoData = customPhotoData
    }
}

public struct ExportSession: Codable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var date: Date
    public var notes: String?
    public var sets: [ExportSet]
    // Metadata (v4, all optional for back-compat).
    public var endedAt: Date?
    public var isLogged: Bool?
    public var planKey: String?
    public var templateName: String?
    public var plannedExerciseNames: [String]?
    public var plannedRepLadder: [Int]?
    public var warmupSeconds: Double?
    public var cooldownSeconds: Double?
    public var prescribedLoadKg: Double?
    public var activePartnerIDs: [String]?
    public var plannedPrescriptions: [PlannedExercisePrescription]?
    /// Unified-plan source session identity; optional for legacy exports.
    public var planSessionID: UUID?
    /// Per-performer prescriptions (field test 2026-08-18 #4, decision D11).
    /// Optional and additive: an export written before this field decodes it as
    /// nil and imports exactly as it always did, so no version bump is needed.
    public var plannedPerformerPrescriptions: [PlannedPerformerPrescription]?
    /// Strength inactivity metadata; optional so older exports decode as nil.
    public var lastMeaningfulActivityAt: Date?
    public var inactivityAutoEndedAt: Date?
    public var endReasonRaw: String?
    public init(id: UUID, title: String, date: Date, notes: String?, sets: [ExportSet],
                endedAt: Date? = nil, isLogged: Bool? = nil, planKey: String? = nil,
                templateName: String? = nil, plannedExerciseNames: [String]? = nil,
                plannedRepLadder: [Int]? = nil, warmupSeconds: Double? = nil,
                cooldownSeconds: Double? = nil, prescribedLoadKg: Double? = nil,
                activePartnerIDs: [String]? = nil,
                plannedPrescriptions: [PlannedExercisePrescription]? = nil,
                plannedPerformerPrescriptions: [PlannedPerformerPrescription]? = nil,
                planSessionID: UUID? = nil,
                lastMeaningfulActivityAt: Date? = nil, inactivityAutoEndedAt: Date? = nil,
                endReasonRaw: String? = nil) {
        self.lastMeaningfulActivityAt = lastMeaningfulActivityAt
        self.inactivityAutoEndedAt = inactivityAutoEndedAt
        self.endReasonRaw = endReasonRaw
        self.id = id; self.title = title; self.date = date; self.notes = notes; self.sets = sets
        self.endedAt = endedAt; self.isLogged = isLogged; self.planKey = planKey
        self.templateName = templateName; self.plannedExerciseNames = plannedExerciseNames
        self.plannedRepLadder = plannedRepLadder; self.warmupSeconds = warmupSeconds
        self.cooldownSeconds = cooldownSeconds; self.prescribedLoadKg = prescribedLoadKg
        self.activePartnerIDs = activePartnerIDs
        self.plannedPrescriptions = plannedPrescriptions
        self.plannedPerformerPrescriptions = plannedPerformerPrescriptions
        self.planSessionID = planSessionID
    }
}

public struct ExportSet: Codable, Equatable, Sendable {
    public var id: UUID
    public var exerciseName: String
    public var category: String?
    public var weightKg: Double
    public var reps: Int
    public var order: Int
    public var isWarmup: Bool
    public var rpe: Double?
    public var note: String?
    public var completedAt: Date
    /// Partner name when the set was performed by someone other than the owner
    /// (field-testing §04, decision #14). nil ⇒ the owner.
    public var performedBy: String?
    /// Load accounting metadata (v3). nil for legacy pre-accounting exports.
    public var barWeightKg: Double?
    public var loadMultiplier: Double?
    public var loadAccountingMode: String?
    /// Bodyweight set flag (v4). nil for legacy exports.
    public var usesBodyweight: Bool?
    /// Set semantic (additive, strength-flow v2). nil = legacy working/warm-up flag only.
    public var kind: String?
    public init(id: UUID, exerciseName: String, category: String?, weightKg: Double,
                reps: Int, order: Int, isWarmup: Bool, rpe: Double?, note: String?, completedAt: Date,
                performedBy: String? = nil,
                barWeightKg: Double? = nil, loadMultiplier: Double? = nil,
                loadAccountingMode: String? = nil, usesBodyweight: Bool? = nil,
                kind: String? = nil) {
        self.id = id; self.exerciseName = exerciseName; self.category = category
        self.weightKg = weightKg; self.reps = reps; self.order = order
        self.isWarmup = isWarmup; self.rpe = rpe; self.note = note; self.completedAt = completedAt
        self.performedBy = performedBy
        self.barWeightKg = barWeightKg; self.loadMultiplier = loadMultiplier
        self.loadAccountingMode = loadAccountingMode; self.usesBodyweight = usesBodyweight
        self.kind = kind
    }
}

public struct ExportCardio: Codable, Equatable, Sendable {
    public var id: UUID
    public var type: String
    public var start: Date
    public var end: Date?
    public var distanceMeters: Double?
    public var activeEnergyKcal: Double?
    public var avgHeartRate: Double?
    public var source: String
    // Metadata + samples (v4, all optional for back-compat).
    public var maxHeartRate: Double?
    public var laps: Int?
    public var targetLaps: Int?
    public var targetDistance: Double?
    public var notes: String?
    public var isLogged: Bool?
    public var customTitle: String?
    public var importedWorkoutKindRaw: String?
    public var recordOriginRaw: String?
    public var healthKitProvenanceData: String?
    public var intervalDetailData: String?
    public var cardioAlgorithmVersionRaw: String?
    public var effectiveRestingHR: Double?
    public var effectiveMaximumHR: Double?
    public var heartRateMaximumSourceRaw: String?
    public var trainingZonePolicyRaw: String?
    public var intensitySummaryData: String?
    public var intensityProfileData: String?
    public var standardMETMinutes: Double?
    public var standardMETValue: Double?
    public var metBasisRaw: String?
    public var metMethodRaw: String?
    public var activityDetailData: String?
    public var hrSamples: [ExportHRSample]?
    public var routeSamples: [ExportRouteSample]?
    public init(id: UUID, type: String, start: Date, end: Date?, distanceMeters: Double?,
                activeEnergyKcal: Double?, avgHeartRate: Double?, source: String,
                maxHeartRate: Double? = nil, laps: Int? = nil, targetLaps: Int? = nil,
                targetDistance: Double? = nil, notes: String? = nil, isLogged: Bool? = nil,
                customTitle: String? = nil, importedWorkoutKindRaw: String? = nil,
                recordOriginRaw: String? = nil, healthKitProvenanceData: String? = nil,
                intervalDetailData: String? = nil,
                cardioAlgorithmVersionRaw: String? = nil, effectiveRestingHR: Double? = nil,
                effectiveMaximumHR: Double? = nil, heartRateMaximumSourceRaw: String? = nil,
                trainingZonePolicyRaw: String? = nil, intensitySummaryData: String? = nil,
                intensityProfileData: String? = nil, standardMETMinutes: Double? = nil,
                standardMETValue: Double? = nil, metBasisRaw: String? = nil,
                metMethodRaw: String? = nil, activityDetailData: String? = nil,
                hrSamples: [ExportHRSample]? = nil, routeSamples: [ExportRouteSample]? = nil) {
        self.id = id; self.type = type; self.start = start; self.end = end
        self.distanceMeters = distanceMeters; self.activeEnergyKcal = activeEnergyKcal
        self.avgHeartRate = avgHeartRate; self.source = source
        self.maxHeartRate = maxHeartRate; self.laps = laps; self.targetLaps = targetLaps
        self.targetDistance = targetDistance; self.notes = notes; self.isLogged = isLogged
        self.customTitle = customTitle; self.importedWorkoutKindRaw = importedWorkoutKindRaw
        self.recordOriginRaw = recordOriginRaw
        self.healthKitProvenanceData = healthKitProvenanceData
        self.intervalDetailData = intervalDetailData
        self.cardioAlgorithmVersionRaw = cardioAlgorithmVersionRaw
        self.effectiveRestingHR = effectiveRestingHR
        self.effectiveMaximumHR = effectiveMaximumHR
        self.heartRateMaximumSourceRaw = heartRateMaximumSourceRaw
        self.trainingZonePolicyRaw = trainingZonePolicyRaw
        self.intensitySummaryData = intensitySummaryData
        self.intensityProfileData = intensityProfileData
        self.standardMETMinutes = standardMETMinutes
        self.standardMETValue = standardMETValue
        self.metBasisRaw = metBasisRaw
        self.metMethodRaw = metMethodRaw
        self.activityDetailData = activityDetailData
        self.hrSamples = hrSamples; self.routeSamples = routeSamples
    }
}

public struct ExportHRSample: Codable, Equatable, Sendable {
    public var t: TimeInterval
    public var bpm: Double
    public init(t: TimeInterval, bpm: Double) { self.t = t; self.bpm = bpm }
}

public struct ExportRouteSample: Codable, Equatable, Sendable {
    public var t: TimeInterval
    public var lat: Double
    public var lon: Double
    public var elevation: Double
    public init(t: TimeInterval, lat: Double, lon: Double, elevation: Double) {
        self.t = t; self.lat = lat; self.lon = lon; self.elevation = elevation
    }
}

public struct ExportAssessment: Codable, Equatable, Sendable {
    public var id: UUID
    public var date: Date
    public var kind: String
    public var value: Double
    public var inputWeight: Double?
    public var inputReps: Int?
    public var exerciseName: String?
    public var protocolName: String?
    public var notes: String?
    public var inputDistance: Double?
    public var inputTime: Double?
    public var inputEndingHR: Double?
    public var inputAge: Int?
    public var inputSex: Int?
    public init(id: UUID, date: Date, kind: String, value: Double,
                inputWeight: Double? = nil, inputReps: Int? = nil, exerciseName: String? = nil,
                protocolName: String? = nil, notes: String? = nil, inputDistance: Double? = nil,
                inputTime: Double? = nil, inputEndingHR: Double? = nil,
                inputAge: Int? = nil, inputSex: Int? = nil) {
        self.id = id; self.date = date; self.kind = kind; self.value = value
        self.inputWeight = inputWeight; self.inputReps = inputReps; self.exerciseName = exerciseName
        self.protocolName = protocolName; self.notes = notes; self.inputDistance = inputDistance
        self.inputTime = inputTime; self.inputEndingHR = inputEndingHR
        self.inputAge = inputAge; self.inputSex = inputSex
    }
}

/// All app/user preferences for a lossless round-trip (v5). The coach's *learned*
/// profile travels in `CadenceExport.coachPreferences`; this carries the rest.
public struct ExportPreferences: Codable, Equatable, Sendable {
    public var unit: String?
    public var distanceUnit: String?
    public var prRule: String?
    public var oneRepMaxFormula: String?
    public var restSeconds: Int?
    public var warmupMinutes: Int?
    public var cooldownMinutes: Int?
    public var autoStartRest: Bool?
    public var idleTimeoutMinutes: Int?
    public var gpsHighAccuracy: Bool?
    public var autoPause: Bool?
    public var intervalColorBlind: Bool?
    public var spokenCues: Bool?
    public var plateRounding: Bool?
    public var autoSaveHealth: Bool?
    public var autoEndOnIdle: Bool?
    public var workoutSounds: Bool?
    public var celebrationStyle: String?
    public var restAlertMode: String?
    public var preWorkoutCountdown: Int?
    public var trainingGoal: String?
    public var experienceLevel: String?
    public var preferredWorkoutStyle: String?
    public var useHRMonitoring: Bool?
    public var recoveryAwareCoachV2: Bool?
    public var favoriteRoutineIDs: [String]?
    public var schedulePreferences: CoachSchedulePreferences?
    /// The coach's learned preference profile, carried losslessly as its own
    /// Codable type (the top-level `coachPreferences` DTO stays for back-compat).
    public var coachProfile: CoachPreferenceProfile?
    /// When the coach last surfaced a fitness-test recommendation (issue 11).
    public var lastTestRecommendationAt: Date?
    /// Per-`AssessmentKind` test-recommendation snooze expiry (rawValue → date).
    public var testRecommendationSnoozes: [String: Date]?
    /// Optional user age for HR-zone estimation (issue 7).
    public var userAge: Int?
    /// Optional user-entered maximum heart rate used by cardio provenance.
    public var cardioMaximumHROverride: Double?
    /// Canonical DB++ equipment IDs the user unchecked for workout/find filtering.
    public var excludedEquipmentIDs: [String]?
    /// Whether the earned Supporter badge is shown on Today.
    public var showSupporterBadge: Bool?
    /// Split announcements, route privacy, shoes and bikes.
    public var activity: ActivityPreferencesSnapshot?
    public init(unit: String? = nil, distanceUnit: String? = nil,
                prRule: String? = nil, oneRepMaxFormula: String? = nil,
                restSeconds: Int? = nil,
                warmupMinutes: Int? = nil, cooldownMinutes: Int? = nil, autoStartRest: Bool? = nil,
                idleTimeoutMinutes: Int? = nil, gpsHighAccuracy: Bool? = nil, autoPause: Bool? = nil,
                intervalColorBlind: Bool? = nil, spokenCues: Bool? = nil, plateRounding: Bool? = nil,
                autoSaveHealth: Bool? = nil, autoEndOnIdle: Bool? = nil, workoutSounds: Bool? = nil,
                celebrationStyle: String? = nil,
                restAlertMode: String? = nil,
                preWorkoutCountdown: Int? = nil, trainingGoal: String? = nil, experienceLevel: String? = nil,
                preferredWorkoutStyle: String? = nil,
                useHRMonitoring: Bool? = nil, recoveryAwareCoachV2: Bool? = nil,
                favoriteRoutineIDs: [String]? = nil,
                schedulePreferences: CoachSchedulePreferences? = nil,
                coachProfile: CoachPreferenceProfile? = nil,
                lastTestRecommendationAt: Date? = nil,
                testRecommendationSnoozes: [String: Date]? = nil,
                userAge: Int? = nil, cardioMaximumHROverride: Double? = nil,
                excludedEquipmentIDs: [String]? = nil,
                showSupporterBadge: Bool? = nil, activity: ActivityPreferencesSnapshot? = nil) {
        self.activity = activity
        self.unit = unit; self.distanceUnit = distanceUnit; self.prRule = prRule; self.oneRepMaxFormula = oneRepMaxFormula
        self.restSeconds = restSeconds; self.warmupMinutes = warmupMinutes; self.cooldownMinutes = cooldownMinutes
        self.autoStartRest = autoStartRest; self.idleTimeoutMinutes = idleTimeoutMinutes
        self.gpsHighAccuracy = gpsHighAccuracy; self.autoPause = autoPause
        self.intervalColorBlind = intervalColorBlind; self.spokenCues = spokenCues; self.plateRounding = plateRounding
        self.autoSaveHealth = autoSaveHealth; self.autoEndOnIdle = autoEndOnIdle; self.workoutSounds = workoutSounds
        self.celebrationStyle = celebrationStyle
        self.restAlertMode = restAlertMode
        self.preWorkoutCountdown = preWorkoutCountdown; self.trainingGoal = trainingGoal
        self.experienceLevel = experienceLevel; self.useHRMonitoring = useHRMonitoring
        self.preferredWorkoutStyle = preferredWorkoutStyle
        self.recoveryAwareCoachV2 = recoveryAwareCoachV2; self.favoriteRoutineIDs = favoriteRoutineIDs
        self.schedulePreferences = schedulePreferences
        self.coachProfile = coachProfile
        self.lastTestRecommendationAt = lastTestRecommendationAt
        self.testRecommendationSnoozes = testRecommendationSnoozes
        self.userAge = userAge
        self.cardioMaximumHROverride = cardioMaximumHROverride
        self.excludedEquipmentIDs = excludedEquipmentIDs
        self.showSupporterBadge = showSupporterBadge
    }
}

// MARK: - Coach preference export DTOs (v2)

public struct ExportCoachPreferences: Codable, Equatable, Sendable {
    public var profileVersion: Int
    public var aerobicPreferences: [ExportAerobicPreference]
    public var strengthPreferences: [ExportStrengthPreference]
    public var avoidedTags: [String]
    public var selectionEvents: [ExportCoachPreferenceEvent]

    public init(profileVersion: Int,
                aerobicPreferences: [ExportAerobicPreference],
                strengthPreferences: [ExportStrengthPreference],
                avoidedTags: [String],
                selectionEvents: [ExportCoachPreferenceEvent]) {
        self.profileVersion = profileVersion
        self.aerobicPreferences = aerobicPreferences
        self.strengthPreferences = strengthPreferences
        self.avoidedTags = avoidedTags
        self.selectionEvents = selectionEvents
    }
}

public struct ExportAerobicPreference: Codable, Equatable, Sendable {
    public var intent: String
    public var modality: String
    public var score: Int
    public var updatedAt: Date

    public init(intent: String, modality: String, score: Int, updatedAt: Date) {
        self.intent = intent; self.modality = modality; self.score = score; self.updatedAt = updatedAt
    }
}

public struct ExportStrengthPreference: Codable, Equatable, Sendable {
    public var pattern: String
    public var exerciseName: String
    public var score: Int
    public var updatedAt: Date

    public init(pattern: String, exerciseName: String, score: Int, updatedAt: Date) {
        self.pattern = pattern; self.exerciseName = exerciseName; self.score = score; self.updatedAt = updatedAt
    }
}

public struct ExportCoachPreferenceEvent: Codable, Equatable, Sendable {
    public var selectedSessionId: String
    public var selectedTitle: String
    public var selectedKind: String
    public var selectedModality: String?
    public var intent: String
    public var alternativeIdsShown: [String]
    public var createdAt: Date

    public init(selectedSessionId: String, selectedTitle: String,
                selectedKind: String, selectedModality: String?,
                intent: String, alternativeIdsShown: [String],
                createdAt: Date) {
        self.selectedSessionId = selectedSessionId
        self.selectedTitle = selectedTitle
        self.selectedKind = selectedKind
        self.selectedModality = selectedModality
        self.intent = intent
        self.alternativeIdsShown = alternativeIdsShown
        self.createdAt = createdAt
    }
}

public extension CoachPreferenceProfile {
    var exportDTO: ExportCoachPreferences {
        ExportCoachPreferences(
            profileVersion: version,
            aerobicPreferences: aerobicPreferences.map { pref in
                ExportAerobicPreference(
                    intent: pref.intent.rawValue,
                    modality: pref.modality.rawValue,
                    score: pref.score,
                    updatedAt: pref.updatedAt
                )
            },
            strengthPreferences: strengthPreferences.map { pref in
                ExportStrengthPreference(
                    pattern: pref.pattern.rawValue,
                    exerciseName: pref.exerciseName,
                    score: pref.score,
                    updatedAt: pref.updatedAt
                )
            },
            avoidedTags: avoidedTags,
            selectionEvents: selectionEvents.map { event in
                ExportCoachPreferenceEvent(
                    selectedSessionId: event.selectedSessionId,
                    selectedTitle: event.selectedTitle,
                    selectedKind: event.selectedKind.rawValue,
                    selectedModality: event.selectedModality?.rawValue,
                    intent: event.intent.rawValue,
                    alternativeIdsShown: event.alternativeIdsShown,
                    createdAt: event.createdAt
                )
            }
        )
    }
}

public enum DataExport {

    /// Maximum encoded backup accepted by the import boundary. The same limit
    /// is applied to plain JSON, gzip, and the legacy asset path.
    public static let maxImportBytes = 256 * 1024 * 1024

    public enum ImportError: Error, Equatable, LocalizedError {
        case inputTooLarge

        public var errorDescription: String? {
            "That backup is too large to import safely. Choose a Cladiron export smaller than 256 MB."
        }
    }

    private static func jsonEncoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        // Compact (no pretty-print): the payload is never rendered as text, it is
        // written to a file and gzipped. Sorted keys keep output deterministic;
        // withoutEscapingSlashes shrinks ISO dates. Round-trip is byte-agnostic —
        // tests compare decoded structs, not formatting.
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return e
    }

    private static func jsonDecoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }

    // MARK: JSON

    public static func encodeJSON(_ export: CadenceExport) throws -> Data {
        try jsonEncoder().encode(export)
    }

    /// Compact JSON compressed as a standard gzip (`.json.gz`) container — the
    /// default share/backup format. HR/route-heavy payloads compress ~15–20×.
    #if canImport(Compression)
    public static func encodeJSONGzipped(_ export: CadenceExport) throws -> Data {
        try DataCompression.gzip(encodeJSON(export))
    }
    #endif

    public static func decodeJSON(_ data: Data) throws -> CadenceExport {
        try jsonDecoder().decode(CadenceExport.self, from: data)
    }

    /// Decodes an exported file regardless of container, sniffing magic bytes so
    /// every historical export stays importable forever:
    /// - `1F 8B` → gzip: inflate, then decode JSON.
    /// - otherwise → plain JSON (all v1–v4 exports), decode directly.
    public static func decodeAny(_ data: Data) throws -> CadenceExport {
        guard data.count <= maxImportBytes else { throw ImportError.inputTooLarge }
        if FITExport.isFIT(data) {
            return CadenceExport(sessions: [], cardio: try FITExport.decode(data))
        }
        #if canImport(Compression)
        if data.count >= 2, data[data.startIndex] == 0x1f, data[data.startIndex + 1] == 0x8b {
            return try decodeJSON(DataCompression.gunzip(data))
        }
        #endif
        return try decodeJSON(data)
    }

    /// Encodes cardio activities as a standards-based FIT activity file.
    /// FIT intentionally carries cardio interchange data only; use JSON for
    /// the lossless Cladiron backup containing strength, assessments, and settings.
    public static func encodeFIT(_ export: CadenceExport) throws -> Data {
        try FITExport.encode(export.cardio)
    }

    public static func decodeFIT(_ data: Data) throws -> CadenceExport {
        CadenceExport(sessions: [], cardio: try FITExport.decode(data))
    }

    public static func isFIT(_ data: Data) -> Bool {
        FITExport.isFIT(data)
    }

    // MARK: CSV (sets, one row per set — the most portable strength format)

    public static func encodeCSV(_ export: CadenceExport) -> String {
        var rows = ["session_id,session_title,session_date,exercise,category,weight_kg,reps,order,is_warmup,rpe,note,completed_at,performed_by"]
        let iso = ISO8601DateFormatter()
        for session in export.sessions {
            for set in session.sets.sorted(by: { $0.order < $1.order }) {
                let fields: [String] = [
                    session.id.uuidString,
                    session.title,
                    iso.string(from: session.date),
                    set.exerciseName,
                    set.category ?? "",
                    String(set.weightKg),
                    String(set.reps),
                    String(set.order),
                    set.isWarmup ? "true" : "false",
                    set.rpe.map { String($0) } ?? "",
                    set.note ?? "",
                    iso.string(from: set.completedAt),
                    set.performedBy ?? ""
                ]
                rows.append(fields.map(csvEscape).joined(separator: ","))
            }
        }
        return rows.joined(separator: "\n")
    }

    static func csvEscape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }
}
