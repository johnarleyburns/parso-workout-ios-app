import Foundation
import CadencePlanning

public let suggestedWorkoutCitationIDs = [
    "acsmResistanceTraining2002",
    "acsmResistanceTraining2026",
    "iversenTimeEfficient2021",
    "volumeDoseResponse",
    // The final peer-reviewed Pelland paper covers both dose-response and
    // fractional direct/indirect-set accounting.
    "pellandDoseResponse2026",
]

public struct SuggestedExerciseCandidate: Codable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let mechanics: Mechanics
    public let primaryMuscles: [String]
    public let secondaryMuscles: [String]
    /// Explicit equipment is a stronger style boundary than a legacy modality
    /// tag. Older stores can carry incomplete modality facets.
    public let equipment: Equipment?
    /// Canonical DB++ setup IDs. Optional for decoding older persisted
    /// suggestion inputs; nil is treated as bodyweight/floor-only compatibility.
    public let requiredSetup: [String]?
    /// False for stretching, plyometrics and cardio: such a movement can never be
    /// suggested as strength work, whatever muscles it lists (decision D3).
    public let volumeEligible: Bool
    public let trainingTypes: [ExerciseTrainingType]
    public let modalities: [ExerciseModality]
    public let sportContexts: [ExerciseSportContext]
    /// Marks a catalog movement that the app has observed in this user's
    /// completed history. Used only by the Personalized chooser option.
    public let isPersonalized: Bool

    /// Strength suggestions may only use movements explicitly classified as
    /// resistance training. An empty classification is intentionally rejected:
    /// it is not enough evidence that a legacy or custom movement is suitable
    /// for closing a muscle-set deficiency.
    public var isResistanceExercise: Bool {
        guard volumeEligible else { return false }
        return trainingTypes.contains(.strength)
            || trainingTypes.contains(.powerlifting)
            || trainingTypes.contains(.olympicWeightlifting)
            || trainingTypes.contains(.strongman)
    }

    public init(id: String, name: String, mechanics: Mechanics,
                primaryMuscles: [String], secondaryMuscles: [String] = [],
                equipment: Equipment? = nil,
                requiredSetup: [String]? = nil,
                volumeEligible: Bool = true,
                trainingTypes: [ExerciseTrainingType] = [.strength],
                modalities: [ExerciseModality] = [],
                sportContexts: [ExerciseSportContext] = [.generalFitness],
                isPersonalized: Bool = false) {
        self.id = id
        self.name = name
        self.mechanics = mechanics
        self.primaryMuscles = primaryMuscles
        self.secondaryMuscles = secondaryMuscles
        self.equipment = equipment
        self.requiredSetup = requiredSetup
        self.volumeEligible = volumeEligible
        self.trainingTypes = trainingTypes
        self.modalities = modalities
        self.sportContexts = sportContexts
        self.isPersonalized = isPersonalized
    }

    public var requiredSetupIDs: [String] { requiredSetup ?? [] }

    /// Builds the value sent to the suggestion engine from the canonical
    /// in-memory catalog. The app uses this as a safe fallback while an existing
    /// SwiftData store is still seeding or when an older store has unusable
    /// exercise facets.
    public init(template: ExerciseTemplate) {
        self.init(id: ExerciseSuggestionExclusionKey.forTemplate(template),
                  name: template.name,
                  mechanics: template.mechanics,
                  primaryMuscles: template.primaryMuscles,
                  secondaryMuscles: template.secondaryMuscles,
                  equipment: template.equipment,
                  requiredSetup: template.requiredSetup,
                  volumeEligible: template.volumeEligible,
                  trainingTypes: template.trainingTypes,
                  modalities: template.modalities,
                  sportContexts: template.sportContexts)
    }

    /// Whether this movement belongs to a training style's own pool.
    public func matches(_ style: SuggestedWorkoutStyle) -> Bool {
        let isOlympicOnly = trainingTypes.contains(.olympicWeightlifting)
            || ExerciseTrainingType.isOlympicOnlyMovement(named: name)
        switch style {
        case .fitness:
            return trainingTypes.contains(.strength)
                && !isOlympicOnly
                && sportContexts == [.generalFitness]
        case .personalized:
            return isPersonalized
        case .bodyweight:
            return equipment == .bodyweight
                || (equipment == nil && modalities.contains(.bodyweight))
        case .powerlifting:
            return trainingTypes.contains(.powerlifting)
        case .olympic:
            return trainingTypes.contains(.olympicWeightlifting)
        case .strongman:
            return trainingTypes.contains(.strongman)
        }
    }
}

/// The kind of training a suggested workout is built from.
///
/// This replaced the minimum / medium / maximal tiers (DB++ adoption, decision
/// D6). Those were the same algorithm at 4, 8 and 12 sets per muscle, so they
/// differed only in how much of one ordering survived the cap — the user was
/// choosing between three lengths of the same workout. Every style now uses the
/// same minimum target, and what varies is the movements, which is what actually
/// differs between training populations.
public enum SuggestedWorkoutStyle: String, CaseIterable, Codable, Equatable, Sendable {
    case personalized, fitness, bodyweight, powerlifting, olympic, strongman

    public var displayName: String {
        switch self {
        case .personalized: {
            #if os(Linux)
            "Personalized"
            #else
            String(localized: "Personalized", bundle: .module)
            #endif
        }()
        case .fitness: {
            #if os(Linux)
            "Fitness"
            #else
            String(localized: "Fitness", bundle: .module)
            #endif
        }()
        case .bodyweight: {
            #if os(Linux)
            "Bodyweight"
            #else
            String(localized: "Bodyweight", bundle: .module)
            #endif
        }()
        case .powerlifting: {
            #if os(Linux)
            "Powerlifting"
            #else
            String(localized: "Powerlifting", bundle: .module)
            #endif
        }()
        case .olympic: {
            #if os(Linux)
            "Olympic Weightlifting"
            #else
            String(localized: "Olympic Weightlifting", bundle: .module)
            #endif
        }()
        case .strongman: {
            #if os(Linux)
            "Strongman"
            #else
            String(localized: "Strongman", bundle: .module)
            #endif
        }()
        }
    }

    /// These are user-facing workout titles, not saved program/plan names.
    /// The history-first option is simply "Lift"; "Personalized Workout" is no
    /// longer used anywhere in the app or Watch.
    public var planName: String {
        #if os(Linux)
        if self == .personalized { return "Lift" }
        #else
        if self == .personalized {
            return String(localized: "Lift", bundle: .module)
        }
        #endif
        return "\(displayName) Workout"
    }

    public var subtitle: String {
        switch self {
        case .personalized: {
            #if os(Linux)
            "History-first movements, with your preferred style filling any gaps."
            #else
            String(localized: "History-first movements, with your preferred style filling any gaps.", bundle: .module)
            #endif
        }()
        case .fitness: {
            #if os(Linux)
            "General gym movements — machines, cables and free weights."
            #else
            String(localized: "General gym movements — machines, cables and free weights.", bundle: .module)
            #endif
        }()
        case .bodyweight: {
            #if os(Linux)
            "No equipment — movements you load with your own body."
            #else
            String(localized: "No equipment — movements you load with your own body.", bundle: .module)
            #endif
        }()
        case .powerlifting: {
            #if os(Linux)
            "Squat, bench and deadlift variations and their accessories."
            #else
            String(localized: "Squat, bench and deadlift variations and their accessories.", bundle: .module)
            #endif
        }()
        case .olympic: {
            #if os(Linux)
            "Snatch, clean and jerk variations, pulls and squats."
            #else
            String(localized: "Snatch, clean and jerk variations, pulls and squats.", bundle: .module)
            #endif
        }()
        case .strongman: {
            #if os(Linux)
            "Carries, loads, drags and odd-object lifts."
            #else
            String(localized: "Carries, loads, drags and odd-object lifts.", bundle: .module)
            #endif
        }()
        }
    }
}

/// Weekly sets per tracked muscle group every style aims at.
public let suggestedWorkoutTargetSetsPerGroup = 4
/// Coach-created strength routines never contain more than this many
/// exercises. Mirrors `CoachSessionLimits.maximumExercisesPerWorkout`.
public let suggestedWorkoutMaximumExercises = CoachSessionLimits.maximumExercisesPerWorkout
/// Working sets per exercise when no completed strength exercise exists.
public let suggestedWorkoutDefaultSetsPerExercise = 3

extension TrainingGoal {
    /// Flat per-set reps (`n,n,n`) for the very first prescription, before any
    /// completed history exists. An explicit, editable product default — not an
    /// individualized or medical prescription.
    public var firstPrescriptionReps: Int {
        switch self {
        case .strength: 3
        case .hypertrophy: 8
        case .endurance: 20
        }
    }
}

/// Why a tracked muscle group below its weekly dose received no planned work.
public enum SuggestedCoverageGapReason: String, Equatable, Sendable {
    /// No eligible exercise trains the group (equipment, exclusions, injury or
    /// recovery filtering removed every candidate).
    case noEligibleExercise
    /// Eligible exercises exist, but none is allowed by the chosen style.
    case styleConstraint
    /// The workout reached the 8-exercise coach cap before this group was covered.
    case exerciseLimit
}

/// A group the plan could not cover, with the exact constraint, so it is never
/// silently omitted.
public struct SuggestedCoverageGap: Equatable, Sendable, Hashable {
    public let muscleID: String
    public let reason: SuggestedCoverageGapReason
    public let explanation: String

    public init(muscleID: String, reason: SuggestedCoverageGapReason, explanation: String) {
        self.muscleID = muscleID
        self.reason = reason
        self.explanation = explanation
    }
}

/// How much completed strength history the suggestion can use. A limited or
/// unavailable history is a warning, never a reason to block generation.
public enum SuggestedWorkoutHistoryQuality: Equatable, Sendable {
    case sufficient
    case limited(workoutCount: Int, workingSetCount: Int)
    case unavailable
}

public struct SuggestedMuscleContribution: Equatable, Sendable {
    public let muscleID: String
    public let weight: Double
    public let plannedSetContribution: Double

    public init(muscleID: String, weight: Double, plannedSetContribution: Double) {
        self.muscleID = muscleID
        self.weight = weight
        self.plannedSetContribution = plannedSetContribution
    }
}

public struct SuggestedWorkoutExercise: Equatable, Sendable {
    public let candidateID: String
    public let name: String
    public let mechanics: Mechanics
    public let plannedSets: Int
    public let repRange: ClosedRange<Int>
    public let contributions: [SuggestedMuscleContribution]
    public let selectionScore: Double
    /// True when the movement came from the chosen style's own pool rather than
    /// the general strength fallback.
    public let isInStyle: Bool

    public init(candidateID: String, name: String, mechanics: Mechanics, plannedSets: Int,
                repRange: ClosedRange<Int>, contributions: [SuggestedMuscleContribution],
                selectionScore: Double, isInStyle: Bool = true) {
        self.candidateID = candidateID
        self.name = name
        self.mechanics = mechanics
        self.plannedSets = plannedSets
        self.repRange = repRange
        self.contributions = contributions
        self.selectionScore = selectionScore
        self.isInStyle = isInStyle
    }
}

/// The auditable explanation attached to one generated movement. These are
/// deliberately value types so the exact inputs used by the solver can travel
/// with the editable draft without coupling SwiftUI to DB++ internals.
public struct SuggestedExerciseRationale: Equatable, Sendable, Hashable {
    public let exerciseName: String
    public let whyExercise: String
    public let whySetRep: String

    public init(exerciseName: String, whyExercise: String, whySetRep: String) {
        self.exerciseName = exerciseName
        self.whyExercise = whyExercise
        self.whySetRep = whySetRep
    }
}

/// Full, collapsed-by-default explanation for a generated workout.
public struct SuggestedWorkoutRationale: Equatable, Sendable, Hashable {
    public let whyWorkout: String
    public let exercises: [SuggestedExerciseRationale]

    public init(whyWorkout: String, exercises: [SuggestedExerciseRationale]) {
        self.whyWorkout = whyWorkout
        self.exercises = exercises
    }

    public func rationale(for exerciseName: String) -> SuggestedExerciseRationale? {
        exercises.first {
            $0.exerciseName.caseInsensitiveCompare(exerciseName) == .orderedSame
        }
    }
}

public struct SuggestedWorkoutOption: Equatable, Sendable {
    public let style: SuggestedWorkoutStyle
    public let plan: WorkoutPlan
    public let exercises: [SuggestedWorkoutExercise]
    public let initialDeficits: [String: Double]
    public let remainingDeficits: [String: Double]
    public let plannedSetTotal: Int
    public let capTrimmingOccurred: Bool
    public let citationIDs: [String]
    /// DB++ provenance carried with a generated suggestion so materialising the
    /// edited draft can preserve the engine plan for later evaluation/adaptation.
    public let enginePlanID: String?
    public let engineRevisionID: String?
    public let enginePlanJSON: Data?
    public let rationale: SuggestedWorkoutRationale?
    /// Tracked groups with a weekly gap that no selected exercise covers, each
    /// with the constraint that prevented coverage.
    public let unsupportedCoverage: [SuggestedCoverageGap]

    /// How many of the chosen movements came from the style's own pool. The
    /// chooser reports this, because a style narrows the movements without ever
    /// leaving a gap unaddressed on purpose (NFR-8).
    public var inStyleExerciseCount: Int { exercises.filter(\.isInStyle).count }

    public init(style: SuggestedWorkoutStyle, plan: WorkoutPlan,
                exercises: [SuggestedWorkoutExercise], initialDeficits: [String: Double],
                remainingDeficits: [String: Double], plannedSetTotal: Int,
                capTrimmingOccurred: Bool, citationIDs: [String],
                enginePlanID: String? = nil, engineRevisionID: String? = nil,
                enginePlanJSON: Data? = nil,
                rationale: SuggestedWorkoutRationale? = nil,
                unsupportedCoverage: [SuggestedCoverageGap] = []) {
        self.unsupportedCoverage = unsupportedCoverage
        self.style = style
        self.plan = plan
        self.exercises = exercises
        self.initialDeficits = initialDeficits
        self.remainingDeficits = remainingDeficits
        self.plannedSetTotal = plannedSetTotal
        self.capTrimmingOccurred = capTrimmingOccurred
        self.citationIDs = citationIDs
        self.enginePlanID = enginePlanID
        self.engineRevisionID = engineRevisionID
        self.enginePlanJSON = enginePlanJSON
        self.rationale = rationale
    }

    public var isLaunchable: Bool { !exercises.isEmpty }
    public var unresolvedDeficits: [String: Double] {
        remainingDeficits.filter { $0.value > SuggestedWorkoutGenerator.epsilon }
    }

    public func withRationale(_ rationale: SuggestedWorkoutRationale) -> SuggestedWorkoutOption {
        SuggestedWorkoutOption(
            style: style, plan: plan, exercises: exercises,
            initialDeficits: initialDeficits, remainingDeficits: remainingDeficits,
            plannedSetTotal: plannedSetTotal,
            capTrimmingOccurred: capTrimmingOccurred,
            citationIDs: citationIDs,
            enginePlanID: enginePlanID,
            engineRevisionID: engineRevisionID,
            enginePlanJSON: enginePlanJSON,
            rationale: rationale,
            unsupportedCoverage: unsupportedCoverage)
    }

    func withUnsupportedCoverage(_ gaps: [SuggestedCoverageGap]) -> SuggestedWorkoutOption {
        SuggestedWorkoutOption(
            style: style, plan: plan, exercises: exercises,
            initialDeficits: initialDeficits, remainingDeficits: remainingDeficits,
            plannedSetTotal: plannedSetTotal,
            capTrimmingOccurred: capTrimmingOccurred,
            citationIDs: citationIDs,
            enginePlanID: enginePlanID,
            engineRevisionID: engineRevisionID,
            enginePlanJSON: enginePlanJSON,
            rationale: rationale,
            unsupportedCoverage: gaps)
    }
}

public struct SuggestedWorkoutDiagnostics: Equatable, Sendable {
    public let rawCandidateCount: Int
    public let indexedCandidateCount: Int
    public let indexBuildCount: Int
    public let invertedListLookupCount: Int
    public let invertedCandidateVisitCount: Int
    public let fullCatalogScanCount: Int
    public let vectorIndexBuildDuration: Duration
    public let allStylesGenerationDuration: Duration

    public init(rawCandidateCount: Int, indexedCandidateCount: Int, indexBuildCount: Int,
                invertedListLookupCount: Int, invertedCandidateVisitCount: Int,
                fullCatalogScanCount: Int, vectorIndexBuildDuration: Duration,
                allStylesGenerationDuration: Duration) {
        self.rawCandidateCount = rawCandidateCount
        self.indexedCandidateCount = indexedCandidateCount
        self.indexBuildCount = indexBuildCount
        self.invertedListLookupCount = invertedListLookupCount
        self.invertedCandidateVisitCount = invertedCandidateVisitCount
        self.fullCatalogScanCount = fullCatalogScanCount
        self.vectorIndexBuildDuration = vectorIndexBuildDuration
        self.allStylesGenerationDuration = allStylesGenerationDuration
    }
}

public struct SuggestedWorkoutBundle: Equatable, Sendable {
    public let options: [SuggestedWorkoutOption]
    public let diagnostics: SuggestedWorkoutDiagnostics
    public let historyQuality: SuggestedWorkoutHistoryQuality
    public let personalizedHistoryWorkoutCount: Int

    public init(options: [SuggestedWorkoutOption], diagnostics: SuggestedWorkoutDiagnostics,
                historyQuality: SuggestedWorkoutHistoryQuality = .sufficient,
                personalizedHistoryWorkoutCount: Int = 0) {
        self.options = options
        self.diagnostics = diagnostics
        self.historyQuality = historyQuality
        self.personalizedHistoryWorkoutCount = max(0, personalizedHistoryWorkoutCount)
    }

    /// One option per style, in `SuggestedWorkoutStyle.allCases` order.
    public func option(_ style: SuggestedWorkoutStyle) -> SuggestedWorkoutOption {
        options.first { $0.style == style } ?? options[0]
    }
}

/// App state needed to ask DB++ for a suggested workout. Keeping this as a
/// value snapshot makes the generator safe to run off the main actor and keeps
/// SwiftData/UI types outside the engine boundary.
public struct SuggestedWorkoutEngineContext: Codable, Equatable, Sendable {
    public let experience: ExperienceLevel
    public let schedule: CoachSchedulePreferences
    public let availableEquipment: [Equipment]
    public let environment: String
    public let asOf: Date

    public init(experience: ExperienceLevel = .intermediate,
                schedule: CoachSchedulePreferences = .default,
                availableEquipment: [Equipment] = Equipment.allCases,
                environment: String = "commercial_gym",
                asOf: Date = Date()) {
        self.experience = experience
        self.schedule = schedule
        self.availableEquipment = availableEquipment
        self.environment = environment
        self.asOf = asOf
    }
}

public struct SuggestedWorkoutInput: Codable, Equatable, Sendable {
    public let completedSetsByMuscle: [String: Double]
    public let candidates: [SuggestedExerciseCandidate]
    /// Candidate IDs used by the user's most recently completed same-day
    /// strength workout. Personalized Today suggestions avoid these movements
    /// once so completing a recommendation produces a genuinely fresh option.
    public let recentlyCompletedCandidateIDs: Set<String>
    /// Encoded finalized app history for DB++'s optional history-aware planning.
    /// The app owns extraction; the engine receives only this immutable snapshot.
    public let historyData: Data?
    public let historyWorkoutCount: Int
    public let historyWorkingSetCount: Int
    /// The muscle groups the plan targets. Deficits are computed over these only —
    /// otherwise the solver spends slots on groups the catalog cannot train
    /// (decision D4).
    public let trackedGroups: Set<MuscleGroup>
    public let preferredSetsPerExercise: Int
    /// Working-set count of the most recently completed, non-deleted strength
    /// exercise (warmups ignored); nil when no usable history exists.
    public let mostRecentExerciseWorkingSets: Int?
    public let trainingGoal: TrainingGoal
    /// The user's preferred workout family. It is a fallback for Personalized
    /// generation when history has no relevant movement, never a replacement for
    /// a relevant movement already found in history.
    public let preferredStyle: SuggestedWorkoutStyle
    public let engineContext: SuggestedWorkoutEngineContext?
    /// Canonical equipment IDs the user currently allows. Nil preserves older
    /// callers/payloads with no restriction.
    public let allowedEquipmentIDs: Set<String>?

    public init(completedSetsByMuscle: [String: Double],
                candidates: [SuggestedExerciseCandidate],
                historyData: Data? = nil,
                historyWorkoutCount: Int = 0,
                historyWorkingSetCount: Int = 0,
                recentlyCompletedCandidateIDs: Set<String> = [],
                trackedGroups: Set<MuscleGroup> = MuscleGroup.defaultTracked,
                preferredSetsPerExercise: Int,
                mostRecentExerciseWorkingSets: Int? = nil,
                trainingGoal: TrainingGoal,
                preferredStyle: SuggestedWorkoutStyle = .fitness,
                engineContext: SuggestedWorkoutEngineContext? = nil,
                allowedEquipmentIDs: Set<String>? = nil) {
        self.completedSetsByMuscle = completedSetsByMuscle
        self.candidates = candidates
        self.recentlyCompletedCandidateIDs = recentlyCompletedCandidateIDs
        self.historyData = historyData
        self.historyWorkoutCount = max(0, historyWorkoutCount)
        self.historyWorkingSetCount = max(0, historyWorkingSetCount)
        self.trackedGroups = trackedGroups.isEmpty ? MuscleGroup.defaultTracked : trackedGroups
        self.preferredSetsPerExercise = preferredSetsPerExercise
        self.mostRecentExerciseWorkingSets = mostRecentExerciseWorkingSets.flatMap { $0 > 0 ? $0 : nil }
        self.trainingGoal = trainingGoal
        self.preferredStyle = preferredStyle == .personalized ? .fitness : preferredStyle
        self.engineContext = engineContext
        self.allowedEquipmentIDs = allowedEquipmentIDs
    }

    /// Candidates left after the global Restrict Equipment policy. Every
    /// generation path indexes this array instead of `candidates`, so Home,
    /// Add Exercise, regenerate, Today, and single-exercise suggestions agree.
    public var restrictedCandidates: [SuggestedExerciseCandidate] {
        guard let allowedEquipmentIDs else { return candidates }
        return candidates.filter {
            EquipmentCatalog.allows(requiredSetup: $0.requiredSetupIDs,
                                    allowed: allowedEquipmentIDs)
        }
    }

    /// A copy with one more candidate removed from the pool, by
    /// `SuggestedExerciseCandidate.id` (the same key
    /// `ExerciseSuggestionExclusionKey.forExercise`/`.forTemplate` produce).
    ///
    /// Exists so the app can regenerate a suggested workout in place the
    /// moment the user excludes one of its exercises — real user report:
    /// excluding an exercise from a suggested workout left it sitting right
    /// there in the plan, because the exclusion only ever affected *future*
    /// suggestion runs, never the one already on screen. `candidates` here
    /// already reflects whatever exclusions were active when the original
    /// suggestion was generated, so this only ever needs to remove the one
    /// newly-excluded id and hand the result straight back to
    /// `SuggestedWorkoutGenerator.generate` for a real from-scratch rerun —
    /// never a patch of the existing plan.
    public func excluding(candidateID: String) -> SuggestedWorkoutInput {
        excluding(candidateIDs: [candidateID])
    }

    public func excluding(candidateIDs: Set<String>) -> SuggestedWorkoutInput {
        guard !candidateIDs.isEmpty else { return self }
        return SuggestedWorkoutInput(
            completedSetsByMuscle: completedSetsByMuscle,
            candidates: candidates.filter { !candidateIDs.contains($0.id) },
            historyData: historyData,
            historyWorkoutCount: historyWorkoutCount,
            historyWorkingSetCount: historyWorkingSetCount,
            recentlyCompletedCandidateIDs: recentlyCompletedCandidateIDs,
            trackedGroups: trackedGroups,
            preferredSetsPerExercise: preferredSetsPerExercise,
            mostRecentExerciseWorkingSets: mostRecentExerciseWorkingSets,
            trainingGoal: trainingGoal,
            preferredStyle: preferredStyle,
            engineContext: engineContext,
            allowedEquipmentIDs: allowedEquipmentIDs)
    }

    /// Default working sets per exercise: the most recent exercise's count, else 3.
    var effectiveSetsPerExercise: Int {
        mostRecentExerciseWorkingSets ?? suggestedWorkoutDefaultSetsPerExercise
    }

    /// Rep range prescribed for suggested exercises: exact flat reps before any
    /// history exists, the goal's range afterwards.
    var prescribedRepRange: ClosedRange<Int> {
        historyWorkoutCount == 0 && historyWorkingSetCount == 0
            ? trainingGoal.firstPrescriptionReps...trainingGoal.firstPrescriptionReps
            : trainingGoal.repRange
    }
}

public enum SuggestedWorkoutGenerator {
    public static let epsilon = 1e-9
    public static let minimumHistoryWorkouts = 3
    public static let minimumHistoryWorkingSets = 12
    public static let minimumPersonalizedWorkouts = 5

    public static func historyQuality(for input: SuggestedWorkoutInput) -> SuggestedWorkoutHistoryQuality {
        guard input.historyWorkoutCount > 0 || input.historyWorkingSetCount > 0 else {
            return .unavailable
        }
        guard input.historyWorkoutCount >= minimumHistoryWorkouts,
              input.historyWorkingSetCount >= minimumHistoryWorkingSets else {
            return .limited(workoutCount: input.historyWorkoutCount,
                            workingSetCount: input.historyWorkingSetCount)
        }
        return .sufficient
    }

    public static func generate(input: SuggestedWorkoutInput) -> SuggestedWorkoutBundle {
        let input = input.excluding(candidateIDs: input.recentlyCompletedCandidateIDs)
        let historyQuality = historyQuality(for: input)
        if let context = input.engineContext,
           let engineBundle = generateWithEngine(input: input, context: context) {
            return engineBundle
        }
        let clock = ContinuousClock()
        let indexStart = clock.now
        let index = SuggestedWorkoutVectorIndex(candidates: input.restrictedCandidates,
                                                tracked: input.trackedGroups)
        let indexDuration = indexStart.duration(to: clock.now)
        let completed = index.muscleSpace.completedVector(input.completedSetsByMuscle)
        let preferredSets = input.effectiveSetsPerExercise

        var counters = Counters()
        let generationStart = clock.now
        // One index, six styles: every style solves the same 4-set-per-group
        // target and differs only in which movements it reaches for first.
        let options = SuggestedWorkoutStyle.allCases.map {
            solve(style: $0, completed: completed, preferredSets: preferredSets,
                  goal: input.trainingGoal, repRange: input.prescribedRepRange,
                  historyWorkoutCount: input.historyWorkoutCount,
                  index: index, counters: &counters)
        }.map { option in
            let option = GeneratedTransitionRestOrder.apply(to: option)
                .withUnsupportedCoverage(unsupportedCoverage(for: option, index: index))
            return option.withRationale(rationale(for: option, input: input))
        }
        let generationDuration = generationStart.duration(to: clock.now)

        return SuggestedWorkoutBundle(
            options: options,
            diagnostics: SuggestedWorkoutDiagnostics(
                rawCandidateCount: index.rawCandidateCount,
                indexedCandidateCount: index.exercises.count,
                indexBuildCount: 1,
                invertedListLookupCount: counters.lookups,
                invertedCandidateVisitCount: counters.visits,
                fullCatalogScanCount: 0,
                vectorIndexBuildDuration: indexDuration,
                allStylesGenerationDuration: generationDuration),
            historyQuality: historyQuality,
            personalizedHistoryWorkoutCount: input.historyWorkoutCount
        )
    }

    /// Generates the single user-facing Lift. Unlike the old
    /// chooser API, this deliberately returns one option and remains launchable
    /// before five workouts: historical movements are preferred once available;
    /// the onboarding style fills only gaps (or supplies the initial pool).
    public static func generatePersonalized(input: SuggestedWorkoutInput) -> SuggestedWorkoutOption {
        let input = input.excluding(candidateIDs: input.recentlyCompletedCandidateIDs)
        let clock = ContinuousClock()
        let indexStart = clock.now
        let index = SuggestedWorkoutVectorIndex(candidates: input.restrictedCandidates,
                                                tracked: input.trackedGroups)
        let indexDuration = indexStart.duration(to: clock.now)
        let completed = index.muscleSpace.completedVector(input.completedSetsByMuscle)
        let preferredSets = input.effectiveSetsPerExercise
        var counters = Counters()
        let generationStart = clock.now
        let option = solve(style: .personalized,
                           completed: completed,
                           preferredSets: preferredSets,
                           goal: input.trainingGoal,
                           repRange: input.prescribedRepRange,
                           historyWorkoutCount: input.historyWorkoutCount,
                           preferredStyle: input.preferredStyle,
                           allowPersonalizedFallback: true,
                           excludedCandidateIDs: input.recentlyCompletedCandidateIDs,
                           volumeAware: true,
                           index: index,
                           counters: &counters)
        _ = SuggestedWorkoutDiagnostics(
            rawCandidateCount: index.rawCandidateCount,
            indexedCandidateCount: index.exercises.count,
            indexBuildCount: 1,
            invertedListLookupCount: counters.lookups,
            invertedCandidateVisitCount: counters.visits,
            fullCatalogScanCount: 0,
            vectorIndexBuildDuration: indexDuration,
            allStylesGenerationDuration: generationStart.duration(to: clock.now))
        let covered = GeneratedTransitionRestOrder.apply(to: option)
            .withUnsupportedCoverage(unsupportedCoverage(for: option, index: index))
        return covered.withRationale(rationale(for: covered, input: input))
    }

    /// Chooses exactly one movement for an existing plan or live workout. The
    /// plan's own prescribed/completed work is added to the weekly vector before
    /// scoring, so this is the same gap solver as full suggestions rather than a
    /// generic random exercise picker.
    public static func suggestSingleExercise(
        input: SuggestedWorkoutInput,
        style: SuggestedWorkoutStyle,
        alreadyAllocatedByMuscle: [String: Double] = [:],
        excludingCandidateIDs: Set<String> = [],
        allowPersonalizedFallback: Bool = false,
        priorityMuscle: MuscleGroup? = nil
    ) -> SuggestedWorkoutExercise? {
        let input = input.excluding(candidateIDs: input.recentlyCompletedCandidateIDs)
        guard style != .personalized || allowPersonalizedFallback
            || input.historyWorkoutCount >= minimumPersonalizedWorkouts else {
            return nil
        }
        let index = SuggestedWorkoutVectorIndex(candidates: input.restrictedCandidates,
                                                tracked: input.trackedGroups)
        let priorityDimension = priorityMuscle.flatMap {
            index.muscleSpace.dimensionByID[$0.rawValue]
        }
        let completed = index.muscleSpace.completedVector(input.completedSetsByMuscle)
        let allocated = index.muscleSpace.completedVector(alreadyAllocatedByMuscle)
        let target = Double(suggestedWorkoutTargetSetsPerGroup)
        let deficits = index.muscleSpace.muscleIDs.indices.map { dimension in
            max(0, target - completed[dimension] - allocated[dimension])
        }
        let preferredSets = input.effectiveSetsPerExercise
        let historyMembership = index.styleMembership[.personalized] ??
            Array(repeating: false, count: index.exercises.count)
        let biasMembership = index.styleMembership[input.preferredStyle] ??
            Array(repeating: true, count: index.exercises.count)
        let inStyle = style == .personalized
            ? (input.historyWorkoutCount >= minimumPersonalizedWorkouts
               ? historyMembership : biasMembership)
            : (index.styleMembership[style] ?? Array(repeating: true, count: index.exercises.count))

        func allowed(_ candidateIndex: Int, restrictedToStyle: Bool) -> Bool {
            guard !excludingCandidateIDs.contains(index.exercises[candidateIndex].candidate.id) else {
                return false
            }
            guard !restrictedToStyle || inStyle[candidateIndex] else { return false }
            let candidate = index.exercises[candidateIndex].candidate
            let policyStyle = style == .personalized ? input.preferredStyle : style
            if policyStyle != .olympic,
               candidate.trainingTypes.contains(.olympicWeightlifting)
                || ExerciseTrainingType.isOlympicOnlyMovement(named: candidate.name) {
                return false
            }
            return true
        }

        func bestCandidate(restrictedToStyle: Bool) -> Selection? {
            var best: Selection?
            for candidateIndex in index.exercises.indices where allowed(candidateIndex,
                                                                        restrictedToStyle: restrictedToStyle) {
                let exercise = index.exercises[candidateIndex]
                let candidateScore = score(exercise, deficits: deficits,
                                           preferredSets: preferredSets,
                                           priorityDimension: priorityDimension)
                guard candidateScore.total > epsilon else { continue }
                let selection = Selection(candidateIndex: candidateIndex,
                                          score: candidateScore,
                                          isInStyle: inStyle[candidateIndex])
                if best == nil || isBetter(selection, than: best!, index: index) {
                    best = selection
                }
            }
            return best
        }

        if let best = bestCandidate(restrictedToStyle: true) ??
            (style == .personalized && input.historyWorkoutCount >= minimumPersonalizedWorkouts
             ? bestCandidateForMembership(biasMembership) : nil) ??
            (style != .bodyweight ? bestCandidate(restrictedToStyle: false) : nil) {
            let exercise = index.exercises[best.candidateIndex]
            return outputExercise(exercise, preferredSets: preferredSets,
                                  repRange: input.prescribedRepRange,
                                  score: best.score.credited,
                                  isInStyle: best.isInStyle,
                                  muscleSpace: index.muscleSpace)
        }

        // A fully covered workout can still need one useful add-on. Keep the
        // style boundary and omit every movement already in the workout.
        let maintenancePool = index.exercises.indices.filter {
            allowed($0, restrictedToStyle: true)
        }
        let fallbackPool = style == .bodyweight ? [] : index.exercises.indices.filter {
            allowed($0, restrictedToStyle: false) && !inStyle[$0]
        }
        let maintenance = (maintenancePool + fallbackPool).sorted { lhs, rhs in
            let left = index.exercises[lhs]
            let right = index.exercises[rhs]
            if left.candidate.mechanics != right.candidate.mechanics {
                return left.candidate.mechanics == .compound
            }
            if left.elements.count != right.elements.count {
                return left.elements.count > right.elements.count
            }
            let nameOrder = left.candidate.name.localizedCaseInsensitiveCompare(right.candidate.name)
            return nameOrder == .orderedAscending ||
                (nameOrder == .orderedSame && left.candidate.id < right.candidate.id)
        }.first
        guard let maintenance else { return nil }
        return outputExercise(index.exercises[maintenance], preferredSets: preferredSets,
                              repRange: input.prescribedRepRange,
                              score: 0, isInStyle: inStyle[maintenance],
                              muscleSpace: index.muscleSpace)

        func bestCandidateForMembership(_ membership: [Bool]) -> Selection? {
            var best: Selection?
            for candidateIndex in index.exercises.indices where membership[candidateIndex] {
                guard !excludingCandidateIDs.contains(index.exercises[candidateIndex].candidate.id) else { continue }
                let candidate = index.exercises[candidateIndex].candidate
                let policyStyle = style == .personalized ? input.preferredStyle : style
                if policyStyle != .olympic && (candidate.trainingTypes.contains(.olympicWeightlifting)
                    || ExerciseTrainingType.isOlympicOnlyMovement(named: candidate.name)) { continue }
                let candidateScore = score(index.exercises[candidateIndex], deficits: deficits,
                                           preferredSets: preferredSets,
                                           priorityDimension: priorityDimension)
                guard candidateScore.total > epsilon else { continue }
                let selection = Selection(candidateIndex: candidateIndex, score: candidateScore,
                                          isInStyle: membership[candidateIndex])
                if best == nil || isBetter(selection, than: best!, index: index) { best = selection }
            }
            return best
        }
    }

    private static func generateWithEngine(
        input: SuggestedWorkoutInput,
        context: SuggestedWorkoutEngineContext
    ) -> SuggestedWorkoutBundle? {
        let generationStart = ContinuousClock.now
        let styles = SuggestedWorkoutStyle.allCases
        // Keep the engine call for one canonical Fitness plan and use the
        // already-indexed app solver for the remaining style projections. The
        // old implementation generated Fitness once and relabeled that plan
        // six ways, which made Bodyweight show Clean and Jerk. Six independent
        // engine passes would fix that but make the chooser unnecessarily slow
        // on a full catalog. The app solver has the explicit style facets and
        // remains deterministic, fast, and editable.
        let index = SuggestedWorkoutVectorIndex(candidates: input.restrictedCandidates,
                                                tracked: input.trackedGroups)
        let completed = index.muscleSpace.completedVector(input.completedSetsByMuscle)
        let preferredSets = input.effectiveSetsPerExercise
        var counters = Counters()
        var options = styles.map {
            solve(style: $0, completed: completed, preferredSets: preferredSets,
                  goal: input.trainingGoal, repRange: input.prescribedRepRange,
                  historyWorkoutCount: input.historyWorkoutCount,
                  index: index, counters: &counters)
        }
        let allowedExerciseKeys = Set(input.restrictedCandidates.map { ExerciseSuggestionExclusionKey.forName($0.name) })
        let olympicCandidateIDs = Set(input.restrictedCandidates
            .filter { $0.trainingTypes.contains(.olympicWeightlifting)
                || ExerciseTrainingType.isOlympicOnlyMovement(named: $0.name) }
            .map(\.id))
        let olympicCandidateNames = Set(input.restrictedCandidates
            .filter { $0.trainingTypes.contains(.olympicWeightlifting)
                || ExerciseTrainingType.isOlympicOnlyMovement(named: $0.name) }
            .map { $0.name.localizedLowercase })
        if let engineOption = TrainingEngineBridge.suggestedWorkout(
            input: input,
            context: context,
            style: .fitness)?.option,
           let fitnessIndex = styles.firstIndex(of: .fitness),
           engineOption.isLaunchable,
           engineOption.exercises.count <= suggestedWorkoutMaximumExercises,
           // Zero history uses the explicit first-prescription defaults; the
           // individualized engine only takes over once real history exists,
           // and only when it still covers every group the local solver can.
           input.historyWorkoutCount > 0,
           unsupportedCoverage(for: engineOption, index: index).count
               <= unsupportedCoverage(for: options[styles.firstIndex(of: .fitness) ?? 0], index: index).count,
           engineOption.exercises.allSatisfy({ exercise in
               allowedExerciseKeys.contains(ExerciseSuggestionExclusionKey.forName(exercise.name))
                   && !olympicCandidateIDs.contains(exercise.candidateID)
                   && !olympicCandidateNames.contains(exercise.name.localizedLowercase)
           }) {
            options[fitnessIndex] = engineOption
        }
        guard options.filter({ $0.style != .personalized }).allSatisfy(\.isLaunchable) else { return nil }
        let duration = generationStart.duration(to: ContinuousClock.now)
        let diagnostics = SuggestedWorkoutDiagnostics(
            rawCandidateCount: input.restrictedCandidates.count,
            indexedCandidateCount: index.exercises.count,
            indexBuildCount: 1,
            invertedListLookupCount: counters.lookups,
            invertedCandidateVisitCount: counters.visits,
            fullCatalogScanCount: 0,
            vectorIndexBuildDuration: .zero,
            allStylesGenerationDuration: duration)
        options = options.map { option in
            let option = GeneratedTransitionRestOrder.apply(to: option)
                .withUnsupportedCoverage(unsupportedCoverage(for: option, index: index))
            return option.withRationale(rationale(for: option, input: input))
        }
        return SuggestedWorkoutBundle(
            options: options,
            diagnostics: diagnostics,
            historyQuality: historyQuality(for: input),
            personalizedHistoryWorkoutCount: input.historyWorkoutCount)
    }

    /// Exact minimum set cover over `masks` (already in tie-break rank order).
    /// Returns indices of a smallest subset covering every group in `required`
    /// that any mask can reach; groups no mask reaches are ignored. Iterative
    /// deepening returns the first smallest solution in rank order, so equal-size
    /// ties are deterministic. Defined objective only: fewest exercises that
    /// touch each group once — not a claim of physiological optimality.
    static func minimumCoverIndices(masks: [UInt32], required: UInt32) -> [Int] {
        let reachable = masks.reduce(UInt32(0)) { $0 | $1 } & required
        guard reachable != 0 else { return [] }
        var chosen: [Int] = []

        func search(_ uncovered: UInt32, _ depth: Int) -> Bool {
            if uncovered == 0 { return true }
            if depth == 0 { return false }
            var maxCover = 0
            var coverCount = [Int](repeating: 0, count: 32)
            for mask in masks {
                let residual = mask & uncovered
                guard residual != 0 else { continue }
                maxCover = max(maxCover, residual.nonzeroBitCount)
                var bits = residual
                while bits != 0 {
                    coverCount[bits.trailingZeroBitCount] += 1
                    bits &= bits - 1
                }
            }
            guard maxCover > 0,
                  (uncovered.nonzeroBitCount + maxCover - 1) / maxCover <= depth else { return false }
            var rarest = -1
            var bits = uncovered
            while bits != 0 {
                let bit = bits.trailingZeroBitCount
                if rarest < 0 || coverCount[bit] < coverCount[rarest] { rarest = bit }
                bits &= bits - 1
            }
            let rarestBit = UInt32(1) << UInt32(rarest)
            let options = masks.indices.filter { masks[$0] & rarestBit != 0 }
            // Drop options whose useful coverage is dominated by another option
            // (equal coverage keeps the better-ranked one).
            let branch = options.filter { candidate in
                let residual = masks[candidate] & uncovered
                return !options.contains { other in
                    guard other != candidate else { return false }
                    let otherResidual = masks[other] & uncovered
                    guard residual & otherResidual == residual else { return false }
                    return residual != otherResidual || other < candidate
                }
            }
            for candidate in branch {
                chosen.append(candidate)
                if search(uncovered & ~masks[candidate], depth - 1) { return true }
                chosen.removeLast()
            }
            return false
        }

        for size in 1...max(1, masks.count) {
            chosen = []
            if search(reachable, size) { return chosen }
        }
        return []
    }

    private struct Counters {
        var lookups = 0
        var visits = 0
    }

    private struct Score {
        let total: Double
        let credited: Double
    }

    private struct Selection {
        let candidateIndex: Int
        let score: Score
        let isInStyle: Bool
    }

    /// Solves one style.
    ///
    /// Two passes, because no sport pool can cover the ontology — Olympic
    /// weightlifting reaches six of twenty muscle groups directly. Pass one fills
    /// the plan from the style's own movements; pass two continues over everything
    /// else for styles that allow general-strength borrowing. Bodyweight is an
    /// explicit equipment boundary and never borrows an external-load movement.
    private static func solve(style: SuggestedWorkoutStyle, completed: [Double],
                              preferredSets: Int, goal: TrainingGoal,
                              repRange: ClosedRange<Int>,
                              historyWorkoutCount: Int,
                              preferredStyle: SuggestedWorkoutStyle = .fitness,
                              allowPersonalizedFallback: Bool = false,
                              excludedCandidateIDs: Set<String> = [],
                              volumeAware: Bool = false,
                              index: SuggestedWorkoutVectorIndex,
                              counters: inout Counters) -> SuggestedWorkoutOption {
        let target = Double(suggestedWorkoutTargetSetsPerGroup)
        let maxVolumeExercises = suggestedWorkoutMaximumExercises
        var capTrimmingOccurred = false
        // A personalized recommendation is a workout, not a single gap alert.
        // Keep a normal session length when enough history movements exist.
        let minPersonalizedExercises = 4
        let initial = index.muscleSpace.deficits(target: target, completed: completed)
        var deficits = initial
        var selected = Array(repeating: false, count: index.exercises.count)
        var choices: [SuggestedWorkoutExercise] = []
        let historyMembership = index.styleMembership[.personalized] ??
            Array(repeating: false, count: index.exercises.count)
        let biasMembership = index.styleMembership[preferredStyle] ??
            Array(repeating: true, count: index.exercises.count)
        let inStyle = style == .personalized && allowPersonalizedFallback
            ? (historyWorkoutCount >= minimumPersonalizedWorkouts ? historyMembership : biasMembership)
            : (index.styleMembership[style] ?? Array(repeating: true, count: index.exercises.count))

        if style == .personalized && historyWorkoutCount < minimumPersonalizedWorkouts && !allowPersonalizedFallback {
            return emptyOption(style: style, goal: goal, initial: initial,
                               muscleSpace: index.muscleSpace)
        }

        /// Coverage objective: choose the minimum number of exercises that
        /// touch every still-required group at least once (exact search), with
        /// deterministic rank-order tie-breaks. Selections beyond the
        /// 8-exercise workout cap are trimmed by largest remaining need and
        /// disclosed through `capTrimmingOccurred` / `unsupportedCoverage`.
        func fill(restrictedToStyle: Bool, membership: [Bool], outputMembership: [Bool]) {
            guard choices.count < maxVolumeExercises else { return }
            var required = UInt32(0)
            for dimension in deficits.indices where deficits[dimension] > epsilon {
                required |= UInt32(1) << UInt32(dimension)
            }
            guard required != 0 else { return }
            counters.lookups += 1
            var pool: [Selection] = []
            for candidateIndex in index.exercises.indices where !selected[candidateIndex] {
                if restrictedToStyle && !membership[candidateIndex] { continue }
                counters.visits += 1
                let exercise = index.exercises[candidateIndex]
                if style == .personalized,
                   excludedCandidateIDs.contains(exercise.candidate.id) {
                    continue
                }
                let policyStyle = style == .personalized ? preferredStyle : style
                if policyStyle != .olympic,
                   (exercise.candidate.trainingTypes.contains(.olympicWeightlifting)
                    || ExerciseTrainingType.isOlympicOnlyMovement(named: exercise.candidate.name)) {
                    continue
                }
                guard exercise.coverageMask & required != 0 else { continue }
                let score = score(exercise, deficits: deficits, preferredSets: preferredSets)
                guard score.total > epsilon else { continue }
                pool.append(Selection(candidateIndex: candidateIndex, score: score,
                                      isInStyle: inStyle[candidateIndex]))
            }
            pool.sort { isBetter($0, than: $1, index: index) }
            let picks = minimumCoverIndices(
                masks: pool.map { index.exercises[$0.candidateIndex].coverageMask },
                required: required)
            // Present largest need first, then larger muscle mass, then rank.
            func need(_ pick: Int) -> (Double, Int) {
                let open = index.exercises[pool[pick].candidateIndex].elements
                    .filter { deficits[$0.dimension] > epsilon }
                return (open.map { deficits[$0.dimension] }.max() ?? 0,
                        open.map { index.muscleSpace.massPriority(of: $0.dimension) }.min() ?? Int.max)
            }
            let ordered = picks.sorted { lhs, rhs in
                let (l, r) = (need(lhs), need(rhs))
                if abs(l.0 - r.0) > epsilon { return l.0 > r.0 }
                if l.1 != r.1 { return l.1 < r.1 }
                return lhs < rhs
            }
            let availableSlots = max(0, maxVolumeExercises - choices.count)
            let accepted = Array(ordered.prefix(availableSlots))
            if accepted.count < picks.count { capTrimmingOccurred = true }
            guard !accepted.isEmpty else { return }
            for pick in accepted {
                let best = pool[pick]
                selected[best.candidateIndex] = true
                let exercise = index.exercises[best.candidateIndex]
                choices.append(outputExercise(exercise, preferredSets: preferredSets,
                                              repRange: repRange, score: best.score.total,
                                              isInStyle: outputMembership[best.candidateIndex],
                                              muscleSpace: index.muscleSpace))
            }
            for pick in accepted {
                for element in index.exercises[pool[pick].candidateIndex].elements {
                    deficits[element.dimension] = 0
                }
            }
        }

        /// One broad movement can touch every deficient group without delivering
        /// enough planned sets to close it. Continue with the personal-history
        /// pool until the weekly dose is met or the editable session cap is
        /// reached, without pulling in a movement the user has never trained.
        func fillVolume(membership: [Bool]) {
            var rounds = 0
            while choices.count < maxVolumeExercises, rounds < maxVolumeExercises {
                let current = recomputeDeficits(initial: initial, exercises: choices,
                                                muscleSpace: index.muscleSpace)
                let hasDeficit = current.contains(where: { $0 > epsilon })
                if !hasDeficit && choices.count >= minPersonalizedExercises { return }
                var best: Selection?
                for candidateIndex in index.exercises.indices where !selected[candidateIndex] {
                    guard membership[candidateIndex] else { continue }
                    let exercise = index.exercises[candidateIndex]
                    if style == .personalized,
                       excludedCandidateIDs.contains(exercise.candidate.id) {
                        continue
                    }
                    let policyStyle = style == .personalized ? preferredStyle : style
                    if policyStyle != .olympic,
                       (exercise.candidate.trainingTypes.contains(.olympicWeightlifting)
                        || ExerciseTrainingType.isOlympicOnlyMovement(named: exercise.candidate.name)) {
                        continue
                    }
                    let score = hasDeficit
                        ? score(exercise, deficits: current, preferredSets: preferredSets)
                        : Score(total: 0, credited: 0)
                    if hasDeficit && score.total <= epsilon { continue }
                    let selection = Selection(candidateIndex: candidateIndex,
                                              score: score, isInStyle: true)
                    if best == nil || isBetter(selection, than: best!, index: index) {
                        best = selection
                    }
                }
                guard let best else { return }
                selected[best.candidateIndex] = true
                let exercise = index.exercises[best.candidateIndex]
                choices.append(outputExercise(exercise, preferredSets: preferredSets,
                                              repRange: repRange, score: best.score.total,
                                              isInStyle: membership[best.candidateIndex],
                                              muscleSpace: index.muscleSpace))
                rounds += 1
            }
        }

        fill(restrictedToStyle: true, membership: inStyle, outputMembership: inStyle)
        if style == .personalized && allowPersonalizedFallback,
           historyWorkoutCount >= minimumPersonalizedWorkouts {
            // Keep history-first ordering, then use the onboarding bias only for
            // muscle gaps history could not cover.
            fill(restrictedToStyle: true, membership: biasMembership,
                 outputMembership: biasMembership)
        }
        if style != .personalized && (style != .bodyweight || !inStyle.contains(true)) {
            fill(restrictedToStyle: false, membership: inStyle, outputMembership: inStyle)
        }
        if style == .personalized && allowPersonalizedFallback {
            // A personalized/history or preferred-style pool is a ranking
            // preference, not permission to leave training gaps unaddressed.
            // For example, a narrow preferred style may contain only one
            // movement ("Circus Bell") while several tracked muscles remain
            // below target. After the preference-first passes above, let the
            // full eligible catalog complete those gaps just as the Fill the
            // Gaps workout does.
            fill(restrictedToStyle: false, membership: inStyle, outputMembership: inStyle)
        }
        if volumeAware {
            fillVolume(membership: inStyle)
        }

        // A suggestion is an on-demand workout, not only a gap-filling alert.
        // Once this week's tracked gaps are already covered, the old solver
        // returned an empty option and the UI incorrectly reported that the
        // exercise catalog was unavailable. Keep the same style preference and
        // offer one maintenance movement so users with substantial history can
        // still review and edit a workout.
        if choices.isEmpty,
           let maintenance = maintenanceSelection(style: style, index: index,
                                                   inStyle: inStyle,
                                                   excludedCandidateIDs: excludedCandidateIDs) {
            let exercise = index.exercises[maintenance]
            choices.append(outputExercise(
                exercise, preferredSets: preferredSets, repRange: repRange,
                score: 0, isInStyle: inStyle[maintenance],
                muscleSpace: index.muscleSpace))
        }

        let remaining = recomputeDeficits(initial: initial, exercises: choices,
                                          muscleSpace: index.muscleSpace)
        let plan = WorkoutPlan(
            id: "coach-suggested-\(style.rawValue)",
            name: style.planName,
            source: .coachSuggested,
            scheme: .strength,
            items: choices.enumerated().map {
                PlanItem(id: $0.offset, movement: $0.element.name,
                         reps: repRange.lowerBound,
                         targetSets: $0.element.plannedSets)
            }
        )
        return SuggestedWorkoutOption(
            style: style,
            plan: plan,
            exercises: choices,
            initialDeficits: index.muscleSpace.dictionary(initial),
            remainingDeficits: index.muscleSpace.dictionary(remaining),
            plannedSetTotal: choices.count * preferredSets,
            capTrimmingOccurred: capTrimmingOccurred,
            citationIDs: suggestedWorkoutCitationIDs
        )
    }

    /// Lists every group with a weekly gap that the selected exercises do not
    /// touch at all, with the exact constraint — never a silent omission.
    private static func unsupportedCoverage(
        for option: SuggestedWorkoutOption,
        index: SuggestedWorkoutVectorIndex
    ) -> [SuggestedCoverageGap] {
        guard option.isLaunchable else { return [] }
        let covered = Set(option.exercises.flatMap { exercise in
            exercise.contributions.filter { $0.plannedSetContribution > epsilon }.map(\.muscleID)
        })
        return index.muscleSpace.muscleIDs.indices.compactMap { dimension in
            let id = index.muscleSpace.muscleIDs[dimension]
            guard (option.initialDeficits[id] ?? 0) > epsilon, !covered.contains(id) else { return nil }
            let name = displayName(id)
            if index.inverted[dimension].isEmpty {
                return SuggestedCoverageGap(
                    muscleID: id, reason: .noEligibleExercise,
                    explanation: {
                        #if os(Linux)
                        "\(name): no eligible exercise trains it with your current equipment, exclusions, and injury or recovery limits."
                        #else
                        String(localized: "\(name): no eligible exercise trains it with your current equipment, exclusions, and injury or recovery limits.", bundle: .module)
                        #endif
                    }())
            }
            if option.capTrimmingOccurred {
                return SuggestedCoverageGap(
                    muscleID: id, reason: .exerciseLimit,
                    explanation: {
                        #if os(Linux)
                        "\(name): the workout reached the \(suggestedWorkoutMaximumExercises)-exercise limit before this group was covered."
                        #else
                        String(localized: "\(name): the workout reached the \(suggestedWorkoutMaximumExercises)-exercise limit before this group was covered.", bundle: .module)
                        #endif
                    }())
            }
            return SuggestedCoverageGap(
                muscleID: id, reason: .styleConstraint,
                explanation: {
                    #if os(Linux)
                    "\(name): the \(option.style.displayName) style allows no remaining eligible exercise that trains it."
                    #else
                    String(localized: "\(name): the \(option.style.displayName) style allows no remaining eligible exercise that trains it.", bundle: .module)
                    #endif
                }())
        }
    }

    private static func emptyOption(style: SuggestedWorkoutStyle, goal: TrainingGoal,
                                    initial: [Double],
                                    muscleSpace: SuggestedWorkoutMuscleSpace) -> SuggestedWorkoutOption {
        let plan = WorkoutPlan(id: "coach-suggested-\(style.rawValue)",
                               name: style.planName, source: .coachSuggested,
                               scheme: .strength, items: [])
        return SuggestedWorkoutOption(
            style: style, plan: plan, exercises: [],
            initialDeficits: muscleSpace.dictionary(initial),
            remainingDeficits: muscleSpace.dictionary(initial),
            plannedSetTotal: 0, capTrimmingOccurred: false,
            citationIDs: suggestedWorkoutCitationIDs)
    }

    private static func rationale(for option: SuggestedWorkoutOption,
                                  input: SuggestedWorkoutInput) -> SuggestedWorkoutRationale {
        let startingGaps = option.initialDeficits
            .filter { $0.value > epsilon }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return MuscleGroup.canonical(lhs.key).map(MuscleGroup.massPriority(for:))
                    ?? Int.max < (MuscleGroup.canonical(rhs.key).map(MuscleGroup.massPriority(for:)) ?? Int.max)
            }
        let gapText: String = {
            guard !startingGaps.isEmpty else { return "your tracked muscle coverage is on target" }
            let names = startingGaps.map { displayName($0.key) }
            return "the biggest gaps in \(names.formatted(.list(type: .and)))"
        }()
        let styleText = option.style == .personalized
            ? "your history-first Personalized style"
            : "your \(option.style.displayName.lowercased()) style"
        let workoutText = {
            #if os(Linux)
            "Built to address \(gapText) with \(styleText). "
            #else
            String(localized: "Built to address \(gapText) with \(styleText). ", bundle: .module)
            #endif
        }()
            + {
                let covered = Set(option.exercises.flatMap { exercise in
                    exercise.contributions
                        .filter { $0.plannedSetContribution > epsilon }
                        .map(\.muscleID)
                })
                let names = covered
                    .compactMap { MuscleGroup.canonical($0)?.displayName }
                    .sorted()
                guard !names.isEmpty else { return "" }
                #if os(Linux)
                return "This session covers \(names.formatted(.list(type: .and))). "
                #else
                return String(localized: "This session covers \(names.formatted(.list(type: .and))). ",
                              bundle: .module)
                #endif
            }()
            + {
                #if os(Linux)
                "It prioritizes the largest need first and covers each group below its weekly dose at least once, for \(option.plannedSetTotal) working sets (an editable estimate, not a cap) for your \(input.trainingGoal.displayName.lowercased()) goal."
                #else
                String(localized: "It prioritizes the largest need first and covers each group below its weekly dose at least once, for \(option.plannedSetTotal) working sets (an editable estimate, not a cap) for your \(input.trainingGoal.displayName.lowercased()) goal.", bundle: .module)
                #endif
            }()

        let unsupportedText = option.unsupportedCoverage.isEmpty ? "" : " "
            + {
                #if os(Linux)
                "Not covered: "
                #else
                String(localized: "Not covered: ", bundle: .module)
                #endif
            }()
            + option.unsupportedCoverage.map(\.explanation).joined(separator: " ")
        let exerciseReasons = option.exercises.map { exercise in
            let contributions = exercise.contributions.filter {
                $0.plannedSetContribution > epsilon
            }
            let direct = contributions
                .filter { $0.weight >= 0.99 }
                .map { displayName($0.muscleID) }
            let secondary = contributions
                .filter { $0.weight < 0.99 }
                .map { displayName($0.muscleID) }
            let directText = direct.isEmpty
                ? ""
                : "direct work for \(direct.formatted(.list(type: .and)))"
            let secondaryText = secondary.isEmpty
                ? ""
                : "secondary work for \(secondary.formatted(.list(type: .and)))"
            let coveredText = [directText, secondaryText]
                .filter { !$0.isEmpty }
                .joined(separator: " and ")
            let gapReasons = coveredText.isEmpty
                ? "a maintenance option after the main gaps were covered"
                : "\(coveredText) toward the open targets"
            let styleReason = exercise.isInStyle
                ? {
                    #if os(Linux)
                    "It matches the selected style."
                    #else
                    String(localized: "It matches the selected style.", bundle: .module)
                    #endif
                }()
                : {
                    #if os(Linux)
                    "It is a general-strength fallback because the selected style did not close that gap."
                    #else
                    String(localized: "It is a general-strength fallback because the selected style did not close that gap.", bundle: .module)
                    #endif
                }()
            let whyExercise = {
                #if os(Linux)
                "Selected for \(gapReasons). \(styleReason)"
                #else
                String(localized: "Selected for \(gapReasons). \(styleReason)", bundle: .module)
                #endif
            }()
            let whySetRep = "\(exercise.plannedSets) sets × \(rangeText(exercise.repRange)) reps, matched to your \(input.trainingGoal.displayName.lowercased()) goal."
            return SuggestedExerciseRationale(exerciseName: exercise.name,
                                              whyExercise: whyExercise,
                                              whySetRep: whySetRep)
        }
        return SuggestedWorkoutRationale(whyWorkout: workoutText + unsupportedText, exercises: exerciseReasons)
    }

    private static func displayName(_ identifier: String) -> String {
        MuscleGroup.canonical(identifier)?.displayName ?? identifier
            .replacingOccurrences(of: "_", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")
    }

    private static func format(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }

    private static func rangeText(_ range: ClosedRange<Int>) -> String {
        range.lowerBound == range.upperBound
            ? String(range.lowerBound)
            : "\(range.lowerBound)–\(range.upperBound)"
    }

    /// Deterministically chooses a style movement for a maintenance suggestion.
    /// If a style has no catalog member, the general catalog fallback preserves
    /// the same disclosure used by gap-filling suggestions.
    private static func maintenanceSelection(
        style: SuggestedWorkoutStyle,
        index: SuggestedWorkoutVectorIndex,
        inStyle: [Bool],
        excludedCandidateIDs: Set<String> = []
    ) -> Int? {
        let preferred = index.exercises.indices.filter {
            inStyle[$0] && !excludedCandidateIDs.contains(index.exercises[$0].candidate.id)
        }
        let fallback = index.exercises.indices.filter {
            !inStyle[$0]
                && !excludedCandidateIDs.contains(index.exercises[$0].candidate.id)
                && (style == .olympic
                    || (!index.exercises[$0].candidate.trainingTypes.contains(.olympicWeightlifting)
                        && !ExerciseTrainingType.isOlympicOnlyMovement(
                            named: index.exercises[$0].candidate.name)))
        }
        let pool = style == .personalized ? preferred : preferred + fallback
        return pool.sorted { lhs, rhs in
            let left = index.exercises[lhs]
            let right = index.exercises[rhs]
            if left.candidate.mechanics != right.candidate.mechanics {
                return left.candidate.mechanics == .compound
            }
            if left.elements.count != right.elements.count {
                return left.elements.count > right.elements.count
            }
            let nameOrder = left.candidate.name.localizedCaseInsensitiveCompare(right.candidate.name)
            if nameOrder != .orderedSame { return nameOrder == .orderedAscending }
            return left.candidate.id < right.candidate.id
        }.first
    }

    private static func score(_ exercise: SuggestedWorkoutIndexedExercise,
                              deficits: [Double], preferredSets: Int,
                              priorityDimension: Int? = nil) -> Score {
        var priority = 0.0
        var other = 0.0
        for element in exercise.elements where deficits[element.dimension] > epsilon {
            let credit = min(deficits[element.dimension], Double(preferredSets) * element.weight)
            if element.dimension == priorityDimension {
                priority += credit
            } else {
                other += credit
            }
        }
        // The selected muscle is the user's explicit goal. Other open gaps remain
        // a tie-break so one exercise can cover them without extra cost.
        let total = priorityDimension == nil
            ? other
            : priority * 1_000 + other
        return Score(total: total, credited: priority + other)
    }

    private static func isBetter(_ lhs: Selection, than rhs: Selection,
                                 index: SuggestedWorkoutVectorIndex) -> Bool {
        if abs(lhs.score.total - rhs.score.total) > epsilon {
            return lhs.score.total > rhs.score.total
        }
        // Only reachable in the fallback pass, where an out-of-style movement can
        // tie one the style pass skipped for another reason.
        if lhs.isInStyle != rhs.isInStyle { return lhs.isInStyle }
        let left = index.exercises[lhs.candidateIndex].candidate
        let right = index.exercises[rhs.candidateIndex].candidate
        if left.mechanics != right.mechanics { return left.mechanics == .compound }
        let leftCoverage = index.exercises[lhs.candidateIndex].elements.count
        let rightCoverage = index.exercises[rhs.candidateIndex].elements.count
        if leftCoverage != rightCoverage { return leftCoverage > rightCoverage }
        let nameOrder = left.name.localizedCaseInsensitiveCompare(right.name)
        if nameOrder != .orderedSame { return nameOrder == .orderedAscending }
        return left.id < right.id
    }

    private static func outputExercise(_ exercise: SuggestedWorkoutIndexedExercise,
                                       preferredSets: Int, repRange: ClosedRange<Int>,
                                       score: Double, isInStyle: Bool,
                                       muscleSpace: SuggestedWorkoutMuscleSpace) -> SuggestedWorkoutExercise {
        SuggestedWorkoutExercise(
            candidateID: exercise.candidate.id,
            name: exercise.candidate.name,
            mechanics: exercise.candidate.mechanics,
            plannedSets: preferredSets,
            repRange: repRange,
            contributions: exercise.elements.map {
                SuggestedMuscleContribution(
                    muscleID: muscleSpace.muscleIDs[$0.dimension],
                    weight: $0.weight,
                    plannedSetContribution: Double(preferredSets) * $0.weight
                )
            },
            selectionScore: score,
            isInStyle: isInStyle
        )
    }

    private static func recomputeDeficits(initial: [Double],
                                          exercises: [SuggestedWorkoutExercise],
                                          muscleSpace: SuggestedWorkoutMuscleSpace) -> [Double] {
        var result = initial
        for exercise in exercises {
            for contribution in exercise.contributions {
                guard let dimension = muscleSpace.dimensionByID[contribution.muscleID] else { continue }
                result[dimension] = max(0, result[dimension] - contribution.plannedSetContribution)
            }
        }
        return result
    }
}
