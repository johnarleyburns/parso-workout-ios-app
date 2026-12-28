import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// Encodes `[String]` as a single delimited `String` for SwiftData storage.
/// A plain `[String]` attribute is persisted via the legacy transformable,
/// which logs "Could not materialize Objective-C class named Array" faults and
/// the `NSKeyedUnarchiveFromData` deprecation. Storing a String avoids both.
/// The delimiter is U+0001 (Start of Heading), which never occurs in our data.
enum StringArray {
    static let separator = "\u{1}"
    static func encode(_ values: [String]) -> String { values.joined(separator: separator) }
    static func decode(_ raw: String) -> [String] {
        raw.isEmpty ? [] : raw.components(separatedBy: separator)
    }
}

/// The complete coach prescription for one exercise. Stored as JSON in the
/// session so each exercise can retain its own set ladder and load.
public struct PlannedSetPrescription: Codable, Equatable, Sendable {
    public var sourceSetID: UUID?
    public var targetReps: Int
    public var targetWeightKg: Double?
    public var targetLoadMode: String?
    public var oneRepMaxPercent: Double?
    public var targetRPE: Double?
    public var restSeconds: Int?
    public var isWarmup: Bool
    /// The plan-level set semantic. Legacy JSON omitted this field and decodes
    /// as `.working` below.
    public var kind: SetKind

    /// Source-compatible initializer retained for clients compiled against the
    /// shipped prescription shape.
    public init(targetReps: Int, targetWeightKg: Double? = nil,
                targetLoadMode: String? = nil, oneRepMaxPercent: Double? = nil) {
        self.init(sourceSetID: nil, targetReps: targetReps,
                  targetWeightKg: targetWeightKg, targetLoadMode: targetLoadMode,
                  oneRepMaxPercent: oneRepMaxPercent)
    }

    public init(sourceSetID: UUID? = nil, targetReps: Int, targetWeightKg: Double? = nil,
                targetLoadMode: String? = nil, oneRepMaxPercent: Double? = nil,
                targetRPE: Double? = nil, restSeconds: Int? = nil,
                isWarmup: Bool = false, kind: SetKind = .working) {
        self.sourceSetID = sourceSetID
        self.targetReps = targetReps
        self.targetWeightKg = targetWeightKg
        self.targetLoadMode = targetLoadMode
        self.oneRepMaxPercent = oneRepMaxPercent
        self.targetRPE = targetRPE
        self.restSeconds = restSeconds
        self.isWarmup = isWarmup
        self.kind = kind == .warmup || isWarmup ? .warmup : kind
    }

    private enum CodingKeys: String, CodingKey {
        case sourceSetID
        case targetReps
        case targetWeightKg
        case targetLoadMode
        case oneRepMaxPercent
        case targetRPE
        case restSeconds
        case isWarmup
        case kind
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.sourceSetID = try container.decodeIfPresent(UUID.self, forKey: .sourceSetID)
        self.targetReps = try container.decode(Int.self, forKey: .targetReps)
        self.targetWeightKg = try container.decodeIfPresent(Double.self, forKey: .targetWeightKg)
        self.targetLoadMode = try container.decodeIfPresent(String.self, forKey: .targetLoadMode)
        self.oneRepMaxPercent = try container.decodeIfPresent(Double.self, forKey: .oneRepMaxPercent)
        self.targetRPE = try container.decodeIfPresent(Double.self, forKey: .targetRPE)
        self.restSeconds = try container.decodeIfPresent(Int.self, forKey: .restSeconds)
        // `isWarmup` was added after the original export shape.
        self.isWarmup = try container.decodeIfPresent(Bool.self, forKey: .isWarmup) ?? false
        self.kind = try container.decodeIfPresent(SetKind.self, forKey: .kind)
            ?? (self.isWarmup ? .warmup : .working)
    }
}

public struct PlannedExercisePrescription: Codable, Equatable, Sendable {
    public var sourceItemID: UUID?
    public var exerciseKey: String?
    public var exerciseName: String
    public var sets: [PlannedSetPrescription]
    public var supersetGroup: String?
    /// Plan-authored rest policy (nil on legacy data). Resolved only through
    /// `TransitionRestResolver`.
    public var defaultRestSeconds: Int?
    public var transitionRestSeconds: Int?

    /// Source-compatible initializer retained for clients compiled against the
    /// shipped prescription shape.
    public init(exerciseName: String, sets: [PlannedSetPrescription], supersetGroup: String? = nil) {
        self.init(sourceItemID: nil, exerciseKey: nil, exerciseName: exerciseName,
                  sets: sets, supersetGroup: supersetGroup)
    }

    public init(sourceItemID: UUID? = nil, exerciseKey: String? = nil,
                exerciseName: String, sets: [PlannedSetPrescription],
                supersetGroup: String? = nil,
                defaultRestSeconds: Int? = nil,
                transitionRestSeconds: Int? = nil) {
        self.defaultRestSeconds = defaultRestSeconds
        self.transitionRestSeconds = transitionRestSeconds
        self.sourceItemID = sourceItemID
        self.exerciseKey = exerciseKey
        self.exerciseName = exerciseName
        self.sets = sets
        self.supersetGroup = supersetGroup
    }
}

/// One performer's prescription for a session. `performerID` is a `Person.id`
/// UUID string; nil means the device owner. Additive (decision **D11**): the
/// owner's plan continues to live in `plannedPrescriptions`, and any performer
/// without an entry here falls back to it, so every legacy session and every
/// older JSON export keeps working untouched.
public struct PlannedPerformerPrescription: Codable, Equatable, Sendable {
    public var performerID: String?
    public var exercises: [PlannedExercisePrescription]

    public init(performerID: String?, exercises: [PlannedExercisePrescription]) {
        self.performerID = performerID
        self.exercises = exercises
    }
}

// MARK: - Models
//
// Persistence compatibility rules (REQUIREMENTS §7, FR-9):
//  • every stored property is optional OR has a default value
//  • every relationship is optional
//  • no @Attribute(.unique) — de-duplication is by stable id
//  • inverse is declared on exactly one side of each relationship
//
// Every entity carries a stable `id` (UUID), `updatedAt`, and `originDevice`
// for record reconciliation. De-duplication is by `id` in the repository
// layer, not by a DB unique constraint.
//
// Rich set/rep/weight detail lives here in SwiftData. HealthKit only ever
// receives a summary HKWorkout (FR-4.3).

// MARK: Exercise

#if canImport(SwiftData)
@Model
#endif
public final class Exercise {
    public var id: UUID = UUID()
    public var name: String = ""
    /// Raw value of `ExerciseCategory`; stored as String for store friendliness.
    public var category: String?
    /// Muscle-group tags (e.g. "chest"). Delimited-String storage (see `StringArray`).
    private var muscleGroupsData: String = ""
    public var isCustom: Bool = false
    // Field-testing §03 facets (all optional/defaulted for store + back-compat).
    /// Raw value of `Equipment`.
    public var equipment: String?
    /// Isolateral / unilateral movement (decision #11).
    public var isLateral: Bool = false
    /// Raw value of `Mechanics` (compound/isolation).
    public var mechanics: String?
    /// Raw value of `Force` (push/pull/static).
    public var force: String?
    /// Canonical muscle ids + search tokens; delimited-String storage.
    private var primaryMusclesData: String = ""
    private var secondaryMusclesData: String = ""
    private var searchKeywordsData: String = ""
    // P2 (CC0 library) facets — public-domain instructions/image/level from
    // free-exercise-db. Optional/defaulted for store + back-compat.
    /// Step-by-step instructions; delimited-String storage (see `StringArray`).
    private var instructionsData: String = ""
    /// Bundled demonstration-image asset id (the source exercise id), if any.
    public var imageName: String?
    /// Owner-supplied demonstration photos for a custom exercise. Stored in the
    /// SwiftData row so the JPEG data is carried by the native backup archive.
    public var customPhotoData1: Data?
    public var customPhotoData2: Data?
    /// Difficulty: beginner / intermediate / expert.
    public var level: String?
    public var isFavorite: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""
    /// Default load-accounting mode for sets of this exercise. Raw `LoadAccountingMode`.
    public var loadAccountingMode: String?

    /// Default bar weight in kg (canonical). For barbell exercises, this is the bar
    /// weight added to the user-entered plate load. Default 0 = not set / no bar.
    public var defaultBarWeightKg: Double = 0
    /// True when the user has explicitly set the accounting mode, overriding the seed.
    public var loadAccountingUserOverride: Bool = false

    // free-exercise-db++ annotation (DB++ adoption phase 3). All optional or
    // defaulted, so the store mirrors them as new nullable columns and an older
    // store keeps opening (decision D7/D12).
    /// `MuscleGroup` raw values the movement trains directly — 1.0 set credit.
    private var directMusclesData: String = ""
    /// Trained indirectly — 0.5 set credit.
    private var indirectMusclesData: String = ""
    /// Stabilise but are not trained — 0.0 credit.
    private var stabilizerMusclesData: String = ""
    /// Raw `ExerciseTrainingType` / `ExerciseModality` / `ExerciseSportContext` values.
    private var trainingTypesData: String = ""
    private var modalitiesData: String = ""
    private var sportContextsData: String = ""
    /// DB++ movement pattern ids — the join key to the muscle-role literature.
    private var movementPatternIDsData: String = ""
    /// False for stretching, plyometrics and cardio: contributes no weekly volume.
    public var volumeEligible: Bool = true
    /// Raw `AnnotationConfidence`. `nil` means these roles are our own mapping,
    /// not a DB++ annotation — the UI says so rather than implying evidence.
    public var annotationConfidence: String?
    /// The free-exercise-db(++) `exerciseId`, for evidence and imagery lookups.
    public var sourceExerciseID: String?
    /// Canonical DB++ setup IDs. Delimited-String storage; empty for custom
    /// exercises and bodyweight/floor-only built-ins.
    private var requiredSetupData: String = ""

    #if canImport(SwiftData)
    @Relationship(deleteRule: .nullify, inverse: \SetEntry.exercise)
    #endif
    public var sets: [SetEntry]? = []

    public init(id: UUID = UUID(),
                name: String = "",
                category: ExerciseCategory? = nil,
                muscleGroups: [String] = [],
                isCustom: Bool = false,
                equipment: Equipment? = nil,
                isLateral: Bool = false,
                mechanics: Mechanics? = nil,
                force: Force? = nil,
                primaryMuscles: [String] = [],
                secondaryMuscles: [String] = [],
                searchKeywords: [String] = [],
                instructions: [String] = [],
                imageName: String? = nil,
                customPhotoData1: Data? = nil,
                customPhotoData2: Data? = nil,
                level: String? = nil,
                isFavorite: Bool = false,
                createdAt: Date = Date(),
                updatedAt: Date = Date(),
                originDevice: String = "",
                loadAccountingMode: LoadAccountingMode? = nil,
                defaultBarWeightKg: Double = 0,
                loadAccountingUserOverride: Bool = false,
                directMuscles: [MuscleGroup] = [],
                indirectMuscles: [MuscleGroup] = [],
                stabilizerMuscles: [MuscleGroup] = [],
                trainingTypes: [ExerciseTrainingType] = [],
                modalities: [ExerciseModality] = [],
                sportContexts: [ExerciseSportContext] = [],
                movementPatternIDs: [String] = [],
                volumeEligible: Bool = true,
                annotationConfidence: AnnotationConfidence? = nil,
                sourceExerciseID: String? = nil,
                requiredSetup: [String] = []) {
        self.id = id
        self.name = name
        self.category = category?.rawValue
        self.muscleGroupsData = StringArray.encode(muscleGroups)
        self.isCustom = isCustom
        self.equipment = equipment?.rawValue
        self.isLateral = isLateral
        self.mechanics = mechanics?.rawValue
        self.force = force?.rawValue
        self.primaryMusclesData = StringArray.encode(primaryMuscles)
        self.secondaryMusclesData = StringArray.encode(secondaryMuscles)
        self.searchKeywordsData = StringArray.encode(searchKeywords)
        self.instructionsData = StringArray.encode(instructions)
        self.imageName = imageName
        self.customPhotoData1 = customPhotoData1
        self.customPhotoData2 = customPhotoData2
        self.level = level
        self.isFavorite = isFavorite
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
        self.loadAccountingMode = loadAccountingMode?.rawValue
        self.defaultBarWeightKg = defaultBarWeightKg
        self.loadAccountingUserOverride = loadAccountingUserOverride
        self.directMusclesData = StringArray.encode(directMuscles.map(\.rawValue))
        self.indirectMusclesData = StringArray.encode(indirectMuscles.map(\.rawValue))
        self.stabilizerMusclesData = StringArray.encode(stabilizerMuscles.map(\.rawValue))
        self.trainingTypesData = StringArray.encode(trainingTypes.map(\.rawValue))
        self.modalitiesData = StringArray.encode(modalities.map(\.rawValue))
        self.sportContextsData = StringArray.encode(sportContexts.map(\.rawValue))
        self.movementPatternIDsData = StringArray.encode(movementPatternIDs)
        self.volumeEligible = volumeEligible
        self.annotationConfidence = annotationConfidence?.rawValue
        self.sourceExerciseID = sourceExerciseID
        self.requiredSetupData = StringArray.encode(requiredSetup)
    }

    public var muscleGroups: [String] {
        get { StringArray.decode(muscleGroupsData) }
        set { muscleGroupsData = StringArray.encode(newValue) }
    }
    public var directMuscles: [MuscleGroup] {
        get { MuscleGroup.canonicalize(StringArray.decode(directMusclesData)) }
        set { directMusclesData = StringArray.encode(newValue.map(\.rawValue)) }
    }
    public var indirectMuscles: [MuscleGroup] {
        get { MuscleGroup.canonicalize(StringArray.decode(indirectMusclesData)) }
        set { indirectMusclesData = StringArray.encode(newValue.map(\.rawValue)) }
    }
    public var stabilizerMuscles: [MuscleGroup] {
        get { MuscleGroup.canonicalize(StringArray.decode(stabilizerMusclesData)) }
        set { stabilizerMusclesData = StringArray.encode(newValue.map(\.rawValue)) }
    }
    public var trainingTypes: [ExerciseTrainingType] {
        get { ExerciseTrainingType.decode(StringArray.decode(trainingTypesData)) }
        set { trainingTypesData = StringArray.encode(newValue.map(\.rawValue)) }
    }
    public var modalities: [ExerciseModality] {
        get { ExerciseModality.decode(StringArray.decode(modalitiesData)) }
        set { modalitiesData = StringArray.encode(newValue.map(\.rawValue)) }
    }
    public var sportContexts: [ExerciseSportContext] {
        get { ExerciseSportContext.decode(StringArray.decode(sportContextsData)) }
        set { sportContextsData = StringArray.encode(newValue.map(\.rawValue)) }
    }
    public var movementPatternIDs: [String] {
        get { StringArray.decode(movementPatternIDsData) }
        set { movementPatternIDsData = StringArray.encode(newValue) }
    }
    public var annotationConfidenceValue: AnnotationConfidence? {
        get { annotationConfidence.flatMap(AnnotationConfidence.init(rawValue:)) }
        set { annotationConfidence = newValue?.rawValue }
    }

    /// The per-set weekly-volume credit this movement gives each muscle group.
    ///
    /// Falls back to primary/secondary when the DB++ role arrays are empty, which
    /// is what keeps custom exercises and a store that has not been re-seeded yet
    /// counting correctly.
    public var volumeCredits: [MuscleGroup: Double] {
        let direct = directMuscles
        if !direct.isEmpty || !indirectMuscles.isEmpty {
            return VolumeCredit.credits(direct: direct, indirect: indirectMuscles,
                                        volumeEligible: volumeEligible)
        }
        let primary = MuscleGroup.canonicalize(primaryMuscles)
        let secondary = MuscleGroup.canonicalize(secondaryMuscles)
            .filter { !primary.contains($0) }
        return VolumeCredit.credits(direct: primary, indirect: secondary,
                                    volumeEligible: volumeEligible)
    }

    /// Weekly-volume credit for one muscle group, honouring `volumeEligible`.
    public func setCredit(for group: MuscleGroup) -> Double {
        volumeCredits[group] ?? 0
    }
    public var primaryMuscles: [String] {
        get { StringArray.decode(primaryMusclesData) }
        set { primaryMusclesData = StringArray.encode(newValue) }
    }
    public var secondaryMuscles: [String] {
        get { StringArray.decode(secondaryMusclesData) }
        set { secondaryMusclesData = StringArray.encode(newValue) }
    }
    public var searchKeywords: [String] {
        get { StringArray.decode(searchKeywordsData) }
        set { searchKeywordsData = StringArray.encode(newValue) }
    }
    public var instructions: [String] {
        get { StringArray.decode(instructionsData) }
        set { instructionsData = StringArray.encode(newValue) }
    }
    /// The owner's custom demonstration photos in display order. Empty for
    /// catalog exercises, which continue to use bundled `imageName` artwork.
    public var customPhotoData: [Data] {
        [customPhotoData1, customPhotoData2].compactMap { $0 }
    }
    public var requiredSetup: [String] {
        get {
            let stored = StringArray.decode(requiredSetupData)
            if !stored.isEmpty { return stored }
            // Older stores may not have been re-seeded yet; the in-memory
            // catalog is the canonical setup source during that window.
            return ExerciseLibrary.template(matching: name)?.requiredSetup ?? []
        }
        set { requiredSetupData = StringArray.encode(newValue) }
    }
    /// Persisted value only; seeding uses this to notice an older empty row.
    var storedRequiredSetup: [String] { StringArray.decode(requiredSetupData) }
    /// Localized presentation instructions. Canonical English remains in
    /// `instructions` for export/identity; custom exercises fall back to it.
    public var localizedInstructions: [String] {
        let localized = ExerciseInstructionsLocalizer.shared.instructions(
            for: name, sourceExerciseID: sourceExerciseID)
        return localized.isEmpty ? instructions : localized
    }

    public var categoryValue: ExerciseCategory? {
        get { category.flatMap(ExerciseCategory.init(rawValue:)) }
        set { category = newValue?.rawValue }
    }
    public var equipmentValue: Equipment? {
        get { equipment.flatMap(Equipment.init(rawValue:)) }
        set { equipment = newValue?.rawValue }
    }
    public var mechanicsValue: Mechanics? {
        get { mechanics.flatMap(Mechanics.init(rawValue:)) }
        set { mechanics = newValue?.rawValue }
    }
    public var forceValue: Force? {
        get { force.flatMap(Force.init(rawValue:)) }
        set { force = newValue?.rawValue }
    }

    public var loadAccountingModeValue: LoadAccountingMode? {
        get { loadAccountingMode.flatMap(LoadAccountingMode.init(rawValue:)) }
        set { loadAccountingMode = newValue?.rawValue }
    }

    /// Derives the default load-accounting mode from equipment, isLateral, and
    /// exercise name. Returns nil for equipment types that don't need accounting
    /// (machine, cable, kettlebell, band).
    public var resolvedLoadAccountingMode: LoadAccountingMode? {
        if let mode = loadAccountingModeValue { return mode }
        return Exercise.defaultLoadAccountingMode(equipment: equipmentValue, isLateral: isLateral, name: name)
    }

    /// Seeds the default accounting mode from equipment + name heuristics.
    /// Returns nil for equipment where the raw entered weight is already correct.
    public static func defaultLoadAccountingMode(equipment: Equipment?, isLateral: Bool, name: String) -> LoadAccountingMode? {
        guard let equipment else { return nil }
        switch equipment {
        case .barbell, .smith:
            return .barbell
        case .bodyweight:
            return .bodyweight
        case .dumbbell:
            if isLateral { return .isolateralDumbbell }
            if Exercise.isSingleDumbbellMovement(name) { return .singleDumbbell }
            return .dualDumbbell
        case .kettlebell:
            if isLateral { return .isolateralKettlebell }
            if Exercise.isSingleKettlebellMovement(name) { return .singleKettlebell }
            // Preserve stored movement classification; all bell modes use entered total weight.
            return .dualKettlebell
        case .machine, .cable, .band, .plyometric:
            return nil
        }
    }

    /// Exercises loaded with plates on a bar: free barbells and the Smith
    /// machine, which is loaded the same way. Nothing else.
    public var usesBarbellPlates: Bool {
        (equipmentValue == .barbell || equipmentValue == .smith) && resolvedLoadAccountingMode == .barbell
    }

    /// Standard bar weight in kg (20.4117 kg ≈ 45 lb).
    public static let defaultBarWeightKg: Double = 45.0 / 2.2046226218487757

    /// Returns the effective default bar weight for this exercise.
    public var effectiveDefaultBarWeightKg: Double {
        if defaultBarWeightKg > 0 { return defaultBarWeightKg }
        if equipmentValue == .barbell { return Exercise.defaultBarWeightKg }
        return 0
    }

    /// Computes the prospective effective load for a new set with the given
    /// user-entered weight, using this exercise's accounting defaults.
    public func prospectiveEffectiveLoadKg(rawWeightKg: Double, barWeightKg: Double? = nil) -> Double {
        guard let mode = resolvedLoadAccountingMode else { return rawWeightKg }
        let bar = barWeightKg ?? effectiveDefaultBarWeightKg
        switch mode {
        case .barbell: return (rawWeightKg + bar)
        case .bodyweight: return rawWeightKg
        case .dualDumbbell: return rawWeightKg
        case .singleDumbbell: return rawWeightKg
        case .isolateralDumbbell: return rawWeightKg
        case .dualKettlebell: return rawWeightKg
        case .singleKettlebell: return rawWeightKg
        case .isolateralKettlebell: return rawWeightKg
        }
    }

    /// Known single-dumbbell movement name patterns (case-insensitive).
    private static let singleDumbbellPatterns: [String] = [
        "skullcrusher", "goblet", "concentration curl", "kickback",
        "one-arm", "single-arm", "single arm", "overhead tricep extension",
        "tate press", "pull-over", "pullover"
    ]

    private static func isSingleDumbbellMovement(_ name: String) -> Bool {
        let lower = name.lowercased()
        return singleDumbbellPatterns.contains { lower.contains($0) }
    }

    /// Known single-kettlebell movement name patterns (case-insensitive).
    /// Phase 4: patterns that indicate the exercise uses one kettlebell at a time
    /// (typically unilateral or alternating movements).
    private static let singleKettlebellPatterns: [String] = [
        "single-arm kettlebell", "single arm kettlebell",
        "one-arm kettlebell", "one arm kettlebell",
        "kettlebell swing", "kettlebell snatch",
        "turkish get-up", "kettlebell halo",
        "kettlebell windmill",
    ]

    private static func isSingleKettlebellMovement(_ name: String) -> Bool {
        let lower = name.lowercased()
        return singleKettlebellPatterns.contains { lower.contains($0) }
    }

    public static let cnsLiftNames: Set<String> = [
        "Clean and Jerk", "Snatch", "Power Clean", "Clean and Press",
        "Clean", "Turkish Get-Up", "Kettlebell Clean", "Kettlebell Swing"
    ]
}

#if !canImport(SwiftData)
extension Exercise: Equatable, Hashable {
    public static func == (lhs: Exercise, rhs: Exercise) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

/// Coarse training split categories (FR-1.1).
public enum ExerciseCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case push, pull, legs, core, cardio, plyometrics, other
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .push: return coreText("Push")
        case .pull: return coreText("Pull")
        case .legs: return coreText("Legs")
        case .core: return coreText("Core")
        case .cardio: return coreText("Cardio")
        case .plyometrics: return coreText("Plyometrics")
        case .other: return coreText("Other")
        }
    }

    /// Presentation only; `displayName` remains the stable English identity
    /// used by search tags and persisted data.
    public var localizedDisplayName: String {
        switch self {
        case .push: return String(localized: "Push", bundle: .module)
        case .pull: return String(localized: "Pull", bundle: .module)
        case .legs: return String(localized: "Legs", bundle: .module)
        case .core: return String(localized: "Core", bundle: .module)
        case .cardio: return String(localized: "Cardio", bundle: .module)
        case .plyometrics: return String(localized: "Plyometrics", bundle: .module)
        case .other: return String(localized: "Other", bundle: .module)
        }
    }
}

// MARK: Session

#if canImport(SwiftData)
@Model
#endif
public final class WorkoutSession {
    /// Explicit rep preferences for this workout, keyed by performer. Additive for old stores.
    public var setEntryRepOverridesJSON: String = ""
    public var id: UUID = UUID()
    public var title: String = ""
    public var date: Date = Date()
    /// When the workout was finalized (field-testing §02). Optional for
    /// store + back-compat; nil means in-progress or a legacy session.
    public var endedAt: Date?
    /// Exercise names pre-loaded when reusing a past workout (field-testing §04,
    /// decision #16). Delimited-String storage (see `StringArray`).
    private var plannedExerciseNamesData: String = ""
    /// Chosen rep scheme (a per-set ladder, e.g. [12,10,8]) applied to every
    /// planned movement when launched from a flexible library template
    /// (feedback batch 3). Empty for fixed presets / ad-hoc sessions.
    /// Delimited-String storage (see `StringArray`).
    private var plannedRepLadderData: String = ""
    /// JSON encoded per-exercise/per-set prescription. Additive and defaulted
    /// for store and legacy sessions.
    private var plannedPrescriptionsData: String = ""
    /// JSON encoded per-performer prescriptions (field test 2026-08-18 #4,
    /// decision **D11**). Additive and defaulted for store and legacy
    /// sessions; `plannedPrescriptions` stays the owner's plan and the fallback.
    private var plannedPerformerPrescriptionsData: String = ""
    public var notes: String?
    /// Name of the template this session was started from, if any (FR-1.6).
    public var templateName: String?
    /// Stable key of the `WorkoutPlan` that launched this session (round4b §B-1):
    /// a strength preset ("preset-5x5"). Resolved via `PlanCatalog`; nil for
    /// ad-hoc sessions and legacy keys (e.g. a removed CrossFit benchmark).
    /// Additive + optional for store + back-compat.
    public var planKey: String?
    /// DB++ plan provenance for generated/adapted sessions. Additive and
    /// optional so existing stores and legacy sessions remain valid.
    public var enginePlanId: String?
    public var engineRevisionId: String?
    public var enginePlanJSON: Data?
    /// Source plan-session identity for the unified planning adapter. Optional
    /// so legacy sessions remain unchanged and manual workouts stay plan-free.
    public var planSessionID: UUID?
    /// Links a live session back to the one-off scheduled workout that created
    /// it. Optional for legacy and unscheduled sessions.
    public var scheduledWorkoutID: UUID?
    /// Original local day key of the scheduled occurrence this session executes;
    /// survives rescheduling and Watch relaunches. Optional and additive.
    public var scheduledOccurrenceDayKey: String?
    /// Links to the summary HKWorkout written for this session (FR-4.3) or the
    /// Watch-ingested workout this came from (FR-2.1). Used for de-dup.
    public var healthKitWorkoutUUID: UUID?
    /// Manually logged after the fact, rather than recorded live (feedback batch 6).
    /// History shows a "Logged" tag. Additive/defaulted for store + back-compat.
    public var isLogged: Bool = false
    public var deletedAt: Date?
    /// Actual warm-up / cool-down time consumed for this session, in seconds; 0 when
    /// none was run (feedback batch 6). Surfaced in the summary alongside duration.
    public var warmupSeconds: Double = 0
    public var cooldownSeconds: Double = 0
    /// Heart-rate samples (JSON `[HRSamplePoint]`, seconds since `date`) captured
    /// during a strength session from the phone HRM/chest strap or the Watch.
    /// Additive and defaulted for store + back-compat; "" when none.
    public var hrSamplesData: String = ""
    /// Guideline-minute / Z1–Z5 split (JSON `CardioMinuteSummary`) derived from
    /// `hrSamplesData` with the same classifier cardio uses. "" when unavailable.
    public var intensitySummaryData: String = ""
    /// True once the user explicitly saved manual cardio minutes (including 0/0).
    /// Additive/defaulted for store + back-compat; cleared when new accepted
    /// physiological data replaces the summary.
    public var hasManualCardioMinutesOverride: Bool = false
    /// Working load (canonical kg) prescribed by the coach when this session was
    /// launched via "Do this workout" (strength-pivot P5.3); 0 = none. Pre-fills the
    /// set keypad for the prescribed movement. Additive/defaulted for store + back-compat.
    public var prescribedLoadKg: Double = 0
    /// UUID strings of active training partners for this session. When empty,
    /// all known partners are shown (backward-compat). Delimited-String storage.
    private var activePartnerIDsData: String = ""
    public var activePartnerIDs: [String] {
        get { StringArray.decode(activePartnerIDsData) }
        set { activePartnerIDsData = StringArray.encode(newValue) }
    }
    /// Last user action that counts toward the strength inactivity clock
    /// (`StrengthInactivityPolicy`). Optional/additive for store + legacy
    /// sessions; nil means "no inactivity tracking" (never auto-ended).
    public var lastMeaningfulActivityAt: Date?
    /// When the app reconciled an inactivity expiry (>= the deadline stored in `endedAt`).
    public var inactivityAutoEndedAt: Date?
    /// Why the session ended: "user" or "inactivity". nil for legacy/in-progress.
    public var endReasonRaw: String?
    /// Durable identity of the applied strength completion (idempotence receipt); additive, nil for legacy.
    public var completionID: String?
    public var updatedAt: Date = Date()
    public var originDevice: String = ""

    #if canImport(SwiftData)
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.session)
    #endif
    public var sets: [SetEntry]? = []

    public init(id: UUID = UUID(),
                title: String = "",
                date: Date = Date(),
                endedAt: Date? = nil,
                notes: String? = nil,
                templateName: String? = nil,
                healthKitWorkoutUUID: UUID? = nil,
                isLogged: Bool = false,
                warmupSeconds: Double = 0,
                cooldownSeconds: Double = 0,
                activePartnerIDsData: String = "",
                planSessionID: UUID? = nil,
                scheduledWorkoutID: UUID? = nil,
                scheduledOccurrenceDayKey: String? = nil,
                updatedAt: Date = Date(),
                originDevice: String = "") {
        self.id = id
        self.title = title
        self.date = date
        self.endedAt = endedAt
        self.notes = notes
        self.templateName = templateName
        self.healthKitWorkoutUUID = healthKitWorkoutUUID
        self.isLogged = isLogged
        self.warmupSeconds = warmupSeconds
        self.cooldownSeconds = cooldownSeconds
        self.activePartnerIDsData = activePartnerIDsData
        self.planSessionID = planSessionID
        self.scheduledWorkoutID = scheduledWorkoutID
        self.scheduledOccurrenceDayKey = scheduledOccurrenceDayKey
        self.updatedAt = updatedAt
        self.originDevice = originDevice
    }

    public var hrSamplePoints: [HRSamplePoint] {
        get {
            guard let data = hrSamplesData.data(using: .utf8), !data.isEmpty else { return [] }
            return (try? JSONDecoder().decode([HRSamplePoint].self, from: data)) ?? []
        }
        set {
            guard !newValue.isEmpty, let data = try? JSONEncoder().encode(newValue) else {
                hrSamplesData = ""
                return
            }
            hrSamplesData = String(decoding: data, as: UTF8.self)
        }
    }

    /// Source/coverage metadata for `hrSamplesData` (JSON `HeartRateCoverage`); additive, "" when none.
    public var hrCoverageData: String = ""
    /// Highest final HR sequence applied from a Watch end_session (-1 when none/unknown); additive.
    public var hrAppliedFinalSequence: Int = -1
    /// True when a completion arrived without usable HR samples and none are stored yet.
    public var hrCompletionPending: Bool = false
    /// Prior HR/summary/coverage retained for one "Restore previous measurements" (JSON
    /// `HeartRateBackup`); replaced by the next repair. "" when none.
    public var hrBackupData: String = ""

    public var hrCoverage: HeartRateCoverage? {
        get { Self.decodeJSON(hrCoverageData) }
        set { hrCoverageData = Self.encodeJSON(newValue) }
    }
    public var hrBackup: HeartRateBackup? {
        get { Self.decodeJSON(hrBackupData) }
        set { hrBackupData = Self.encodeJSON(newValue) }
    }
    private static func decodeJSON<T: Decodable>(_ s: String) -> T? {
        guard let d = s.data(using: .utf8), !d.isEmpty else { return nil }
        return try? JSONDecoder().decode(T.self, from: d)
    }
    private static func encodeJSON<T: Encodable>(_ v: T?) -> String {
        guard let v, let d = try? JSONEncoder().encode(v) else { return "" }
        return String(decoding: d, as: UTF8.self)
    }

    public var intensitySummary: CardioMinuteSummary? {
        get {
            guard let data = intensitySummaryData.data(using: .utf8), !data.isEmpty else { return nil }
            return try? JSONDecoder().decode(CardioMinuteSummary.self, from: data)
        }
        set {
            guard let newValue, let data = try? intensitySummaryEncoder().encode(newValue) else {
                intensitySummaryData = ""
                return
            }
            intensitySummaryData = String(decoding: data, as: UTF8.self)
        }
    }

    /// Overrides the cardio minutes with hand-entered moderate / vigorous minutes
    /// (HR link failed). Drops the HR-derived split so it can't contradict them.
    public func setManualCardioMinutes(moderate: Int, vigorous: Int) {
        intensitySummary = (intensitySummary ?? .manual(moderate: 0, vigorous: 0, sessionDuration: duration))
            .withManualMinutes(moderate: moderate, vigorous: vigorous)
        hasManualCardioMinutesOverride = true
        updatedAt = Date()
    }

    /// Explicit override, or a high-confidence legacy manual summary: activity
    /// metadata method, empty zones, and nonzero manual duration.
    public var isManualCardioMinutesOverride: Bool {
        if hasManualCardioMinutesOverride { return true }
        guard let s = intensitySummary else { return false }
        return s.method == .activityMetadata && s.confidence == .high && s.zoneDurations.isEmpty
            && s.moderateDuration + s.vigorousDuration > 0
    }

    /// Stores the session's HR samples and the guideline split they imply.
    /// No samples → both cleared (no invented credit).
    public func recordHeartRate(_ samples: [HRSamplePoint], profile: CardioIntensityProfile,
                                source: HeartRateSource = .phone, at date: Date = Date()) {
        hrSamplePoints = samples
        hrCoverage = samples.isEmpty ? nil : HeartRateCoverage.measure(samples, source: source, at: date)
        hasManualCardioMinutesOverride = false
        guard !samples.isEmpty else { intensitySummary = nil; return }
        let duration = max(duration, samples.map(\.t).max() ?? 0)
        intensitySummary = CardioMinuteAccumulator.summarize(duration: duration, samples: samples, profile: profile)
        updatedAt = Date()
    }

    /// Planned movements in order, each at most once (case-insensitive, first
    /// position wins). Normalizing on read as well as write repairs sessions
    /// already stored with a duplicate, which crashed the live workout on every
    /// refresh and relaunch (#991).
    public var plannedExerciseNames: [String] {
        get { Self.distinctNames(StringArray.decode(plannedExerciseNamesData)) }
        set { plannedExerciseNamesData = StringArray.encode(Self.distinctNames(newValue)) }
    }

    private static func distinctNames(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0.lowercased()).inserted }
    }

    /// The chosen per-set rep ladder for a flexible-template launch (e.g. 12-10-8).
    public var plannedRepLadder: [Int] {
        get { StringArray.decode(plannedRepLadderData).compactMap(Int.init) }
        set { plannedRepLadderData = StringArray.encode(newValue.map(String.init)) }
    }

    /// Full prescription when available; otherwise a backward-compatible
    /// synthesis from the legacy session fields.
    public var plannedPrescriptions: [PlannedExercisePrescription] {
        get {
            if !plannedPrescriptionsData.isEmpty,
               let data = plannedPrescriptionsData.data(using: .utf8),
               let value = try? JSONDecoder().decode([PlannedExercisePrescription].self, from: data) {
                return value
            }
            guard !plannedExerciseNames.isEmpty, !plannedRepLadder.isEmpty else { return [] }
            return plannedExerciseNames.map { name in
                PlannedExercisePrescription(
                    exerciseName: name,
                    sets: plannedRepLadder.map { PlannedSetPrescription(targetReps: $0, targetWeightKg: prescribedLoadKg > 0 ? prescribedLoadKg : nil) })
            }
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue) else {
                plannedPrescriptionsData = ""
                return
            }
            plannedPrescriptionsData = String(decoding: data, as: UTF8.self)
            // The rich prescription is the authoritative plan identity. Keep
            // the legacy display projection in lockstep so a phone/Watch payload
            // cannot render an older substitute while executing newer sets.
            let names = newValue.map(\.exerciseName)
            if !names.isEmpty { plannedExerciseNames = names }
        }
    }

    /// Applies prescriptions without discarding planned/ad-hoc exercise names
    /// that do not have a prescription yet. The `plannedPrescriptions` setter
    /// intentionally replaces the legacy name projection when a whole plan is
    /// applied; add-one-exercise flows must preserve the rest of the workout.
    public func setPlannedPrescriptionsPreservingExerciseNames(
        _ prescriptions: [PlannedExercisePrescription]
    ) {
        let existing = plannedExerciseNames
        plannedPrescriptions = prescriptions
        var merged = existing
        for prescription in prescriptions where !merged.contains(where: {
            $0.caseInsensitiveCompare(prescription.exerciseName) == .orderedSame
        }) {
            merged.append(prescription.exerciseName)
        }
        plannedExerciseNames = merged
    }

    /// Every performer's prescription, including the owner's (`performerID` nil).
    /// Empty for any session planned before this field existed.
    public var plannedPerformerPrescriptions: [PlannedPerformerPrescription] {
        get {
            guard !plannedPerformerPrescriptionsData.isEmpty,
                  let data = plannedPerformerPrescriptionsData.data(using: .utf8),
                  let value = try? JSONDecoder().decode([PlannedPerformerPrescription].self, from: data)
            else { return [] }
            return value
        }
        set {
            guard !newValue.isEmpty, let data = try? JSONEncoder().encode(newValue) else {
                plannedPerformerPrescriptionsData = ""
                return
            }
            plannedPerformerPrescriptionsData = String(decoding: data, as: UTF8.self)
        }
    }

    /// The sets one performer was **explicitly planned** for on one movement, or
    /// nil when nothing was planned for them there. Unlike
    /// `plannedPrescriptions(forPerformerID:)` this never substitutes the owner's
    /// plan, so a caller can tell "the user asked for this" from "nobody said".
    /// That distinction is what lets an entered plan outrank logged history
    /// (field test 2026-08-19 #1).
    public func explicitPlannedSets(forPerformerID id: UUID?,
                                    exerciseName: String) -> [PlannedSetPrescription]? {
        let match: [PlannedExercisePrescription]
        if let stored = plannedPerformerPrescriptions.first(where: { $0.performerID == id?.uuidString }) {
            match = stored.exercises
        } else if id == nil {
            match = plannedPrescriptions
        } else {
            return nil
        }
        let sets = match.first {
            $0.exerciseName.caseInsensitiveCompare(exerciseName) == .orderedSame
        }?.sets
        return (sets?.isEmpty ?? true) ? nil : sets
    }

    /// The prescription for one performer, falling back to the owner's plan when
    /// that performer has no stored entry (legacy sessions, or a partner added
    /// after planning).
    public func plannedPrescriptions(forPerformerID id: UUID?) -> [PlannedExercisePrescription] {
        if let match = plannedPerformerPrescriptions.first(where: { $0.performerID == id?.uuidString }) {
            return match.exercises
        }
        return plannedPrescriptions
    }

    /// Sets in logged order.
    public var orderedSets: [SetEntry] {
        (sets ?? []).sorted { $0.order < $1.order }
    }

    /// Whether any set is logged. Use this instead of `orderedSets.isEmpty` when
    /// filtering history: it does not sort, or read, every set of every session.
    public var hasSets: Bool {
        !(sets ?? []).isEmpty
    }

    /// Count of logged sets without sorting. Use instead of `orderedSets.count`
    /// wherever only the count is needed (mirrors `hasSets`'s guidance above).
    public var setsCount: Int { (sets ?? []).count }

    /// Count of distinct exercises without sorting into appearance order. Use
    /// instead of `exercisesInOrder.count` wherever only the count is needed.
    public var distinctExerciseCount: Int {
        Set((sets ?? []).compactMap { $0.exercise?.id }).count
    }

    /// Wall-clock duration from start to finalize (field-testing §02). Falls
    /// back to the span between first and last logged set when `endedAt` is
    /// absent (legacy sessions), else zero.
    public var duration: TimeInterval {
        if let endedAt { return max(0, endedAt.timeIntervalSince(date)) }
        let stamps = orderedSets.map(\.completedAt)
        guard let first = stamps.min(), let last = stamps.max() else { return 0 }
        return max(0, last.timeIntervalSince(first))
    }

    /// Distinct exercises in this session, in first-appearance order.
    public var exercisesInOrder: [Exercise] {
        Self.distinctExercises(inOrder: orderedSets)
    }

    /// Distinct exercises from an already-ordered set list, in first-appearance
    /// order. Lets a caller that already holds `orderedSets` avoid sorting twice.
    public static func distinctExercises(inOrder sets: [SetEntry]) -> [Exercise] {
        var seen = Set<UUID>()
        var result: [Exercise] = []
        for set in sets {
            guard let ex = set.exercise else { continue }
            if seen.insert(ex.id).inserted { result.append(ex) }
        }
        return result
    }

    /// SF Symbol for history rows (feedback batch 6): an all-bodyweight session →
    /// the traditional-strength figure, otherwise the dumbbell. Gives strength
    /// rows the leading glyph they lacked. Legacy CrossFit sessions (logged before
    /// the feature was removed) still map to the functional-training glyph.
    public var symbol: String {
        if title.localizedCaseInsensitiveContains("crossfit") {
            return "figure.strengthtraining.functional"
        }
        let working = orderedSets.filter { !$0.isWarmup }
        if !working.isEmpty, working.allSatisfy({ $0.usesBodyweight }) {
            return "figure.strengthtraining.traditional"
        }
        return "dumbbell"
    }

    /// Single source of truth for "workout in progress" (field-test-fixes Phase A).
    /// Ended implies finalized; deleted is soft-deleted; isLogged is a manual
    /// after-the-fact log. Both the coach pipeline and the Resume card use this
    /// predicate exclusively.
    public var isResumable: Bool {
        endedAt == nil && deletedAt == nil && !isLogged
    }

    /// A non-warmup owner set with entered reps is durable training history.
    /// Legacy stores predate `endedAt` and can therefore contain real completed
    /// workouts with both `endedAt == nil` and `isLogged == false`.
    public var completedOwnerWorkingSetCount: Int {
        orderedSets.filter { !$0.isWarmup && $0.isOwnerSet && $0.reps > 0 }.count
    }

    /// Shared history boundary for coaching and engine exports. The explicit
    /// lifecycle flags remain authoritative for current sessions; recorded
    /// working sets provide the back-compat path for older stores.
    public var countsAsStrengthHistory: Bool {
        deletedAt == nil && (endedAt != nil || isLogged || completedOwnerWorkingSetCount > 0)
    }

    /// Total working volume (kg) across the owner's non-warmup sets. Partner
    /// sets are excluded (field-testing §04, decision #13). Uses effective load
    /// for new-accounting sets, raw weight for legacy sets.
    public var totalVolume: Double {
        orderedSets.filter { !$0.isWarmup && $0.isOwnerSet }
            .reduce(0) { $0 + WorkoutMath.volume(weight: $1.effectiveLoadKg, reps: $1.reps) }
    }
}

#if !canImport(SwiftData)
extension WorkoutSession: Equatable, Hashable {
    public static func == (lhs: WorkoutSession, rhs: WorkoutSession) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

// MARK: SetEntry

#if canImport(SwiftData)
@Model
#endif
public final class SetEntry {
    public var id: UUID = UUID()
    /// Canonical weight in kilograms. UI converts to/from the display unit.
    public var weight: Double = 0
    public var reps: Int = 0
    public var order: Int = 0
    public var isWarmup: Bool = false
    /// The plan-level set semantic for a logged set. `nil` is an ordinary working
    /// set; warm-ups remain canonical in `isWarmup`. Additive/defaulted so older
    /// stores migrate without a destructive change (strength-flow v2 R6).
    public var kindRaw: String?
    /// A bodyweight set (feedback batch 3): the movement is performed at body
    /// weight and `weight` holds only the *added* external load (0 = pure
    /// bodyweight, e.g. a strict pull-up; >0 = a weighted variant like a
    /// weighted dip). Optional/defaulted for store + back-compat.
    public var usesBodyweight: Bool = false
    /// Rate of perceived exertion, 1...10 (FR-1.2). Optional.
    public var rpe: Double?
    public var note: String?
    public var completedAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""
    /// Snapshotted bar weight in kg for barbell exercises. The bar weight added to
    /// the user-entered plate load when computing effective load. Default 0.
    public var barWeightKg: Double = 0
    /// Retained for export/schema compatibility. The app never applies a
    /// pairing multiplier; calculations use the entered load as-is.
    public var loadMultiplier: Double = 1.0
    /// Snapshotted load-accounting mode. Raw `LoadAccountingMode`. nil = legacy set
    /// without accounting metadata (effective load = weight).
    public var loadAccountingMode: String?

    /// Cross-store exercise identity used by the legacy split. The
    /// relationship remains during the migration window, but readers can keep
    /// a set when the related Exercise lives in another SwiftData
    /// configuration or is temporarily unavailable.
    public var exerciseID: UUID?
    public var exerciseKey: String?
    public var exerciseNameSnapshot: String?
    /// Cross-store performer identity. nil means the device owner.
    public var performerID: UUID?

    // To-one relationships (inverses declared on the parents above).
    public var session: WorkoutSession?
    public var exercise: Exercise?
    /// Who performed the set (field-testing §04). nil ⇒ the owner ("me").
    /// Partner sets are kept distinct: excluded from the owner's PRs/volume/
    /// trends and never written to the owner's HealthKit (decision #13).
    public var performedBy: Person?

    public init(id: UUID = UUID(),
                weight: Double = 0,
                reps: Int = 0,
                order: Int = 0,
                isWarmup: Bool = false,
                usesBodyweight: Bool = false,
                rpe: Double? = nil,
                note: String? = nil,
                completedAt: Date = Date(),
                updatedAt: Date = Date(),
                originDevice: String = "",
                session: WorkoutSession? = nil,
                exercise: Exercise? = nil,
                performedBy: Person? = nil,
                barWeightKg: Double = 0,
                loadMultiplier: Double = 1.0,
                loadAccountingMode: String? = nil,
                exerciseID: UUID? = nil,
                exerciseKey: String? = nil,
                exerciseNameSnapshot: String? = nil,
                performerID: UUID? = nil,
                kind: SetKind = .working) {
        self.id = id
        self.weight = weight
        self.reps = reps
        self.order = order
        self.isWarmup = isWarmup || kind == .warmup
        self.kindRaw = kind == .working || kind == .warmup ? nil : kind.rawValue
        self.usesBodyweight = usesBodyweight
        self.rpe = rpe
        self.note = note
        self.completedAt = completedAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
        self.session = session
        self.exercise = exercise
        self.performedBy = performedBy
        self.barWeightKg = barWeightKg
        self.loadMultiplier = loadMultiplier
        self.loadAccountingMode = loadAccountingMode
        self.exerciseID = exerciseID ?? exercise?.id
        self.exerciseKey = exerciseKey ?? exercise.map { ExerciseKey(raw: $0.name).raw }
        self.exerciseNameSnapshot = exerciseNameSnapshot ?? exercise?.name
        self.performerID = performerID ?? (performedBy?.isMe == true ? nil : performedBy?.id)
    }

    /// True when the set belongs to the device owner (nobody attributed, or the
    /// "me" person). Partner sets are false.
    public var isOwnerSet: Bool {
        guard let p = performedBy else { return true }
        return p.isMe
    }

    /// The set's semantic. Warm-up is canonicalized into `isWarmup`; every other
    /// kind is stored additively in `kindRaw`.
    public var kind: SetKind {
        get {
            if isWarmup { return .warmup }
            guard let kindRaw, let value = SetKind(rawValue: kindRaw) else { return .working }
            return value
        }
        set {
            if newValue == .warmup {
                isWarmup = true
                kindRaw = nil
            } else {
                isWarmup = false
                kindRaw = newValue == .working ? nil : newValue.rawValue
            }
        }
    }

    /// Reads the movement name through the live relationship first and falls
    /// back to the stable snapshot written for the split-store migration.
    /// Progress and other history readers must use this instead of
    /// `exercise?.name`: a migrated set can briefly have no live relationship,
    /// which used to make every lift look like it had no sessions.
    public var resolvedExerciseName: String? {
        if let name = exercise?.name.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }
        if let snapshot = exerciseNameSnapshot?.trimmingCharacters(in: .whitespacesAndNewlines),
           !snapshot.isEmpty {
            return snapshot
        }
        return nil
    }

    /// Backfills the additive cross-store references from legacy relationships.
    /// Calling this before a write/export is idempotent and intentionally does
    /// not clear an existing snapshot when the relationship is unavailable.
    public func refreshCrossStoreReferences() {
        if let exercise {
            exerciseID = exercise.id
            exerciseKey = ExerciseKey(raw: exercise.name).raw
            exerciseNameSnapshot = exercise.name
        }
        if let performer = performedBy {
            performerID = performer.isMe ? nil : performer.id
        }
    }

    public var loadAccountingModeValue: LoadAccountingMode? {
        get { loadAccountingMode.flatMap(LoadAccountingMode.init(rawValue:)) }
        set { loadAccountingMode = newValue?.rawValue }
    }

    /// The effective load in kg for calculations (PRs, volume, trends, etc.).
    /// For new-accounting sets, transforms the user-entered weight by the
    /// accounting mode, bar weight, and multiplier. Legacy sets without
    /// accounting metadata return the stored weight as-is.
    public var effectiveLoadKg: Double {
        guard let mode = loadAccountingModeValue else { return weight }
        switch mode {
        case .barbell:
            return weight + barWeightKg
        case .bodyweight:
            return weight
        case .dualDumbbell:
            return weight
        case .singleDumbbell:
            return weight * 1.0
        case .isolateralDumbbell:
            return weight
        case .dualKettlebell:
            return weight
        case .singleKettlebell:
            return weight * 1.0
        case .isolateralKettlebell:
            return weight
        }
    }
}

#if !canImport(SwiftData)
extension SetEntry: Equatable, Hashable {
    public static func == (lhs: SetEntry, rhs: SetEntry) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

// MARK: Person (training partners, field-testing §04)

#if canImport(SwiftData)
@Model
#endif
public final class Person {
    public var id: UUID = UUID()
    public var name: String = ""
    /// The device owner. Exactly one Person should be `isMe`; nil attribution
    /// also means the owner.
    public var isMe: Bool = false
    /// A partner the user removed from their active training roster. Archived
    /// people stay attached to historical sets (so those sets keep their real
    /// attribution) but are hidden from partner pickers and new plans.
    public var isArchived: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""

    #if canImport(SwiftData)
    @Relationship(deleteRule: .nullify, inverse: \SetEntry.performedBy)
    #endif
    public var sets: [SetEntry]? = []

    public init(id: UUID = UUID(),
                name: String = "",
                isMe: Bool = false,
                isArchived: Bool = false,
                createdAt: Date = Date(),
                updatedAt: Date = Date(),
                originDevice: String = "") {
        self.id = id
        self.name = name
        self.isMe = isMe
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
    }
}

#if !canImport(SwiftData)
extension Person: Equatable, Hashable {
    public static func == (lhs: Person, rhs: Person) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

// MARK: Templates (FR-1.6)

#if canImport(SwiftData)
@Model
#endif
public final class SessionTemplate {
    public var id: UUID = UUID()
    public var name: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""

    #if canImport(SwiftData)
    @Relationship(deleteRule: .cascade, inverse: \TemplateExercise.template)
    #endif
    public var exercises: [TemplateExercise]? = []

    public init(id: UUID = UUID(),
                name: String = "",
                createdAt: Date = Date(),
                updatedAt: Date = Date(),
                originDevice: String = "") {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
    }

    public var orderedExercises: [TemplateExercise] {
        (exercises ?? []).sorted { $0.order < $1.order }
    }
}

#if !canImport(SwiftData)
extension SessionTemplate: Equatable, Hashable {
    public static func == (lhs: SessionTemplate, rhs: SessionTemplate) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

#if canImport(SwiftData)
@Model
#endif
public final class TemplateExercise {
    public var id: UUID = UUID()
    public var exerciseName: String = ""
    public var order: Int = 0
    public var targetSets: Int = 3
    public var targetReps: Int = 8
    public var template: SessionTemplate?

    public init(id: UUID = UUID(),
                exerciseName: String = "",
                order: Int = 0,
                targetSets: Int = 3,
                targetReps: Int = 8,
                template: SessionTemplate? = nil) {
        self.id = id
        self.exerciseName = exerciseName
        self.order = order
        self.targetSets = targetSets
        self.targetReps = targetReps
        self.template = template
    }
}

#if !canImport(SwiftData)
extension TemplateExercise: Equatable, Hashable {
    public static func == (lhs: TemplateExercise, rhs: TemplateExercise) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

// MARK: Cardio (FR-2 / FR-5.3)

#if canImport(SwiftData)
@Model
#endif
public final class CardioWorkout {
    public var id: UUID = UUID()
    /// Raw value of `CardioType`.
    public var type: String = CardioType.other.rawValue
    public var start: Date = Date()
    public var end: Date?
    /// Meters.
    public var distance: Double?
    public var activeEnergy: Double?      // kcal
    public var avgHeartRate: Double?      // bpm
    public var maxHeartRate: Double?      // bpm
    /// Swimming (round4b feedback #3): completed laps and the lap goal, if set.
    /// Optional/additive for store + back-compat; nil for non-swim workouts.
    public var laps: Int?
    public var targetLaps: Int?
    /// Optional distance goal in meters for a run/walk/cycle (feedback batch 8): the
    /// user can target e.g. 5K/10K when starting; the live screen shows progress and
    /// history shows whether it was met. Additive/optional for store + back-compat.
    public var targetDistance: Double?
    /// Raw value of `CardioSource`.
    public var source: String = CardioSource.iphone.rawValue
    public var healthKitWorkoutUUID: UUID?
    public var notes: String?
    /// Manually logged after the fact, rather than recorded live (feedback batch 6).
    /// History shows a "Logged" tag. Additive/defaulted for store + back-compat.
    public var isLogged: Bool = false
    public var deletedAt: Date?
    /// Free-text label for an "Other Cardio" workout (e.g. "Rowing", "Yardwork");
    /// nil ⇒ use the type's display name (feedback batch 6).
    public var customTitle: String?
    /// Preserved HKWorkoutActivityType for imported workouts so the coach can
    /// distinguish imported strength from unknown cardio. nil for app-authored
    /// workouts. Additive/defaulted for store + back-compat.
    public var importedWorkoutKindRaw: String?
    /// Raw `CardioRecordOrigin`; nil for legacy rows (see `originValue`). Local-only.
    public var recordOriginRaw: String?
    /// Versioned JSON `HealthKitWorkoutProvenance`; "" when absent.
    public var healthKitProvenanceData: String = ""
    public var updatedAt: Date = Date()
    public var originDevice: String = ""
    /// Interval (HIIT/boxing) structure as JSON (`IntervalSummary`), so history can
    /// show rounds + work/rest + warm-up/cool-down. Additive; "" for non-interval
    /// workouts (feedback batch 4 / roadmap P5).
    public var intervalDetailData: String = ""
    /// Additive cardio-intensity provenance. Empty/nil means a legacy record.
    public var cardioAlgorithmVersionRaw: String?
    public var effectiveRestingHR: Double?
    public var effectiveMaximumHR: Double?
    public var heartRateMaximumSourceRaw: String?
    public var trainingZonePolicyRaw: String?
    public var intensitySummaryData: String = ""
    public var intensityProfileData: String = ""
    public var standardMETMinutes: Double?
    public var standardMETValue: Double?
    public var metBasisRaw: String?
    public var metMethodRaw: String?
    /// Pauses, laps, sensors, shoes and best efforts as JSON (`CardioActivityDetail`).
    /// Additive; "" when there is nothing beyond the fields above.
    public var activityDetailData: String = ""
    /// Route and heart rate of an activity imported from a file, packed together
    /// (`ActivityTrackArchive`). A history of thousands of activities would
    /// otherwise need millions of sample rows.
    #if canImport(SwiftData)
    @Attribute(.externalStorage)
    #endif
    public var trackArchive: Data?

    #if canImport(SwiftData)
    @Relationship(deleteRule: .cascade, inverse: \HRSample.cardio)
    #endif
    public var hrSamples: [HRSample]? = []

    #if canImport(SwiftData)
    @Relationship(deleteRule: .cascade, inverse: \RouteSample.cardio)
    #endif
    public var routeSamples: [RouteSample]? = []

    public init(id: UUID = UUID(),
                type: CardioType = .other,
                start: Date = Date(),
                end: Date? = nil,
                distance: Double? = nil,
                activeEnergy: Double? = nil,
                avgHeartRate: Double? = nil,
                maxHeartRate: Double? = nil,
                laps: Int? = nil,
                targetLaps: Int? = nil,
                targetDistance: Double? = nil,
                source: CardioSource = .iphone,
                healthKitWorkoutUUID: UUID? = nil,
                notes: String? = nil,
                 isLogged: Bool = false,
                 customTitle: String? = nil,
                 importedWorkoutKind: ImportedWorkoutKind? = nil,
                 updatedAt: Date = Date(),
                 originDevice: String = "") {
        self.id = id
        self.type = type.rawValue
        self.start = start
        self.end = end
        self.distance = distance
        self.activeEnergy = activeEnergy
        self.avgHeartRate = avgHeartRate
        self.maxHeartRate = maxHeartRate
        self.laps = laps
        self.targetLaps = targetLaps
        self.targetDistance = targetDistance
        self.source = source.rawValue
        self.healthKitWorkoutUUID = healthKitWorkoutUUID
        self.notes = notes
        self.isLogged = isLogged
        self.customTitle = customTitle
        self.importedWorkoutKindRaw = importedWorkoutKind?.rawValue
        self.updatedAt = updatedAt
        self.originDevice = originDevice
    }

    /// Display title — the free-text label for an "Other Cardio" workout, else the
    /// type's name (feedback batch 6).
    public var displayTitle: String {
        if let t = customTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
            return t
        }
        return typeValue.displayName
    }

    public var typeValue: CardioType {
        get { CardioType(rawValue: type) ?? .other }
        set { type = newValue.rawValue }
    }

    public var sourceValue: CardioSource {
        get { CardioSource(rawValue: source) ?? .iphone }
        set { source = newValue.rawValue }
    }

    public var importedWorkoutKind: ImportedWorkoutKind? {
        get { importedWorkoutKindRaw.flatMap(ImportedWorkoutKind.init(rawValue:)) }
        set { importedWorkoutKindRaw = newValue?.rawValue }
    }

    public var duration: TimeInterval {
        guard let end else { return 0 }
        return end.timeIntervalSince(start)
    }

    /// Typed view over `intervalDetailData` (JSON in/out); nil when absent.
    public var intervalSummary: IntervalSummary? {
        get {
            guard !intervalDetailData.isEmpty,
                  let data = intervalDetailData.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(IntervalSummary.self, from: data)
        }
        set {
            guard let newValue,
                  let data = try? JSONEncoder().encode(newValue),
                  let json = String(data: data, encoding: .utf8) else {
                intervalDetailData = ""
                return
            }
            intervalDetailData = json
        }
    }

    public var cardioAlgorithmVersion: CardioAlgorithmVersion? {
        get { cardioAlgorithmVersionRaw.flatMap(CardioAlgorithmVersion.init(rawValue:)) }
        set { cardioAlgorithmVersionRaw = newValue?.rawValue }
    }

    public var trainingZonePolicy: TrainingZonePolicy? {
        get { trainingZonePolicyRaw.flatMap(TrainingZonePolicy.init(rawValue:)) }
        set { trainingZonePolicyRaw = newValue?.rawValue }
    }

    public var intensitySummary: CardioMinuteSummary? {
        get {
            guard let data = intensitySummaryData.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(CardioMinuteSummary.self, from: data)
        }
        set {
            guard let newValue,
                  let data = try? intensitySummaryEncoder().encode(newValue),
                  let json = String(data: data, encoding: .utf8) else {
                intensitySummaryData = ""
                return
            }
            intensitySummaryData = json
        }
    }

    public var intensityProfile: CardioIntensityProfile? {
        get {
            guard let data = intensityProfileData.data(using: .utf8) else { return nil }
            return try? JSONDecoder().decode(CardioIntensityProfile.self, from: data)
        }
        set {
            guard let newValue,
                  let data = try? JSONEncoder().encode(newValue),
                  let json = String(data: data, encoding: .utf8) else {
                intensityProfileData = ""
                return
            }
            intensityProfileData = json
        }
    }

    public var orderedHRSamples: [HRSample] {
        (hrSamples ?? []).sorted { $0.t < $1.t }
    }

    public var orderedRouteSamples: [RouteSample] {
        (routeSamples ?? []).sorted { $0.t < $1.t }
    }
}

#if !canImport(SwiftData)
extension CardioWorkout: Equatable, Hashable {
    public static func == (lhs: CardioWorkout, rhs: CardioWorkout) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

public enum CardioType: String, CaseIterable, Codable, Sendable, Identifiable {
    case run, cycle, swim, boxing, hiit, walk, rowing, elliptical, stairClimber, dance, other

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        switch raw {
        case "stairs", "stair_climber", "stairClimber": self = .stairClimber
        default: self = CardioType(rawValue: raw) ?? .other
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .run: return coreText("Run")
        case .cycle: return coreText("Cycle")
        case .swim: return coreText("Swim")
        case .boxing: return coreText("Boxing")
        case .hiit: return "HIIT"
        case .walk: return coreText("Walk")
        case .rowing: return coreText("Rowing")
        case .elliptical: return coreText("Elliptical")
        case .stairClimber: return coreText("Stairs")
        case .dance: return coreText("Dance")
        case .other: return coreText("Custom")
        }
    }
    public var symbol: String {
        switch self {
        case .run: return "figure.run"
        case .cycle: return "figure.outdoor.cycle"
        case .swim: return "figure.pool.swim"
        case .boxing: return "figure.boxing"
        case .hiit: return "figure.highintensity.intervaltraining"
        case .walk: return "figure.walk"
        case .rowing: return "figure.rower"
        case .elliptical: return "figure.elliptical"
        case .stairClimber: return "figure.stairs"
        case .dance: return "figure.dance"
        case .other: return "figure.mixed.cardio"
        }
    }
    /// Outdoor types benefit from GPS route tracking (FR-2.2).
    public var usesGPS: Bool {
        switch self {
        case .run, .cycle, .walk, .rowing: return true
        default: return false
        }
    }
}

/// The HealthKit distance quantity a cardio type maps to, decoupled from
/// HealthKit so it is headlessly testable (field-test batch 2026-08-20 P8).
public enum CardioDistanceKind: Equatable, Sendable {
    case walkingRunning, cycling, swimming, rowing
}

public extension CardioType {
    var distanceKind: CardioDistanceKind {
        switch self {
        case .run, .walk: .walkingRunning
        case .cycle: .cycling
        case .swim: .swimming
        case .rowing: .rowing
        case .boxing, .hiit, .elliptical, .stairClimber, .dance, .other: .walkingRunning
        }
    }
}

public enum CardioSource: String, CaseIterable, Codable, Sendable {
    case watch, iphone, strap, machine

    /// "iPhone", not "Iphone".
    public var displayName: String { self == .iphone ? "iPhone" : rawValue.capitalized }
}

// MARK: - Readiness check-in (recovery-aware redesign)

/// Optional once-daily self-assessment. Never required — missing readiness
/// lowers Coach's confidence and keeps conservative time gates.
#if canImport(SwiftData)
@Model
#endif
public final class ReadinessEntry {
    public var id: UUID = UUID()
    public var date: Date = Date()
    /// 1 (very sore) to 5 (no soreness at all).
    public var muscleSoreness: Int = 3
    /// 1 (exhausted) to 5 (full of energy).
    public var fatigueEnergy: Int = 3
    /// 1 (terrible) to 5 (great).
    public var sleepQuality: Int = 3
    /// 1 (very stressed) to 5 (completely relaxed).
    public var stressMood: Int = 3
    /// Safety flag: the user reports pain or illness concern. If true, Coach
    /// suppresses hard recommendations and shows neutral safety copy.
    public var hasPainOrIllnessConcern: Bool = false
    public var updatedAt: Date = Date()

    public init(id: UUID = UUID(), date: Date = Date(),
                muscleSoreness: Int = 3, fatigueEnergy: Int = 3,
                sleepQuality: Int = 3, stressMood: Int = 3,
                hasPainOrIllnessConcern: Bool = false, updatedAt: Date = Date()) {
        self.id = id
        self.date = date
        self.muscleSoreness = muscleSoreness
        self.fatigueEnergy = fatigueEnergy
        self.sleepQuality = sleepQuality
        self.stressMood = stressMood
        self.hasPainOrIllnessConcern = hasPainOrIllnessConcern
        self.updatedAt = updatedAt
    }
}

#if !canImport(SwiftData)
extension ReadinessEntry: Equatable, Hashable {
    public static func == (lhs: ReadinessEntry, rhs: ReadinessEntry) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

#if canImport(SwiftData)
@Model
#endif
public final class HRSample {
    public var id: UUID = UUID()
    /// Seconds since workout start.
    public var t: TimeInterval = 0
    public var bpm: Double = 0
    public var cardio: CardioWorkout?

    public init(id: UUID = UUID(), t: TimeInterval = 0, bpm: Double = 0, cardio: CardioWorkout? = nil) {
        self.id = id
        self.t = t
        self.bpm = bpm
        self.cardio = cardio
    }
}

#if !canImport(SwiftData)
extension HRSample: Equatable, Hashable {
    public static func == (lhs: HRSample, rhs: HRSample) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

#if canImport(SwiftData)
@Model
#endif
public final class RouteSample {
    public var id: UUID = UUID()
    public var t: TimeInterval = 0
    public var lat: Double = 0
    public var lon: Double = 0
    public var elevation: Double = 0
    public var cardio: CardioWorkout?

    public init(id: UUID = UUID(), t: TimeInterval = 0, lat: Double = 0, lon: Double = 0, elevation: Double = 0, cardio: CardioWorkout? = nil) {
        self.id = id
        self.t = t
        self.lat = lat
        self.lon = lon
        self.elevation = elevation
        self.cardio = cardio
    }
}

#if !canImport(SwiftData)
extension RouteSample: Equatable, Hashable {
    public static func == (lhs: RouteSample, rhs: RouteSample) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

// MARK: HRM Device (FR-4.4)

#if canImport(SwiftData)
@Model
#endif
public final class HRMDevice {
    /// CoreBluetooth peripheral identifier.
    public var id: UUID = UUID()
    public var name: String = ""
    public var lastBattery: Int?
    public var isDefault: Bool = false
    public var lastConnectedAt: Date?
    public var updatedAt: Date = Date()

    public init(id: UUID = UUID(),
                name: String = "",
                lastBattery: Int? = nil,
                isDefault: Bool = false,
                lastConnectedAt: Date? = nil,
                updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.lastBattery = lastBattery
        self.isDefault = isDefault
        self.lastConnectedAt = lastConnectedAt
        self.updatedAt = updatedAt
    }
}

#if !canImport(SwiftData)
extension HRMDevice: Equatable, Hashable {
    public static func == (lhs: HRMDevice, rhs: HRMDevice) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

/// Sorted keys keep the stored summary string byte-stable so repeated saves compare equal.
private func intensitySummaryEncoder() -> JSONEncoder {
    let e = JSONEncoder()
    e.outputFormatting = [.sortedKeys]
    return e
}
