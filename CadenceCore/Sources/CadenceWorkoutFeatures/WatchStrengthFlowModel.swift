import CadenceFeatures
import Foundation
#if canImport(SwiftData)
import SwiftData
#endif
import Observation
import CadenceCore

public struct WatchSetHistoryLine: Equatable, Sendable, Identifiable {
    public var id: Int
    public var setID: UUID?
    public var label: String
    public var weightText: String
    public var reps: Int
    public var rpe: Double?
    public var isWarmup: Bool

    public init(id: Int, setID: UUID? = nil, label: String, weightText: String,
                reps: Int, rpe: Double? = nil, isWarmup: Bool) {
        self.id = id
        self.setID = setID
        self.label = label
        self.weightText = weightText
        self.reps = reps
        self.rpe = rpe
        self.isWarmup = isWarmup
    }
}

public struct WatchPerformerOption: Equatable, Sendable, Identifiable {
    public var id: Int { index }
    public let index: Int
    public let name: String
    public let isMe: Bool

    public init(index: Int, name: String, isMe: Bool) {
        self.index = index
        self.name = name
        self.isMe = isMe
    }
}

/// Truthful outcome of an Add Exercise attempt on the Watch.
public enum WatchExerciseAddResult: Equatable, Sendable {
    case added(name: String)
    case alreadyPresent(name: String)
    case unavailable(name: String)
    case saveFailed(name: String)
}

/// Pure presentation rules for Add Exercise, with no clock involved: a tap on a
/// visible row is always acted on, and only stale *search data* is rejected.
public enum WatchExerciseAddPresenter {
    public enum Feedback: Equatable, Sendable { case success, failure }

    public struct Outcome: Equatable, Sendable {
        public let message: String
        public let feedback: Feedback
        /// True when the picker should hand off to the Plan page.
        public let returnsToPlan: Bool
    }

    public static func outcome(for result: WatchExerciseAddResult) -> Outcome {
        switch result {
        case .added(let name):
            return Outcome(message: "Added \(name)", feedback: .success, returnsToPlan: true)
        case .alreadyPresent(let name):
            return Outcome(message: "\(name) is already in this workout", feedback: .failure, returnsToPlan: false)
        case .unavailable(let name):
            return Outcome(message: "Couldn't add \(name). Try again or pick another.", feedback: .failure, returnsToPlan: false)
        case .saveFailed(let name):
            return Outcome(message: "Couldn't save \(name). Try again.", feedback: .failure, returnsToPlan: false)
        }
    }

    /// Search results apply only if they belong to the newest search and query.
    public static func acceptsSearchResults(generation: Int, current: Int,
                                            searchedQuery: String, currentQuery: String) -> Bool {
        generation == current
            && currentQuery.trimmingCharacters(in: .whitespacesAndNewlines) == searchedQuery
    }
}

struct WatchActivePerformer: Equatable {
    let remoteID: String
    let displayName: String
    let localPerson: Person? // nil for owner
}

/// Read-only source of phone-synced set-default history (owner only for now).
public protocol WatchSetDefaultHistoryProviding {
    func history(exerciseKey: String, performerID: String, performerName: String?) -> PerformerSetPlanner.History
}

/// Adapter over the Watch's durable snapshot persistence; loads on each call so a
/// newly synced snapshot is seen immediately and phone absence changes nothing.
public struct PersistedWatchSetDefaultHistory: WatchSetDefaultHistoryProviding {
    private let persistence: WatchSetDefaultSnapshotPersistence
    public init(persistence: WatchSetDefaultSnapshotPersistence = WatchSetDefaultSnapshotPersistence()) {
        self.persistence = persistence
    }
    public func history(exerciseKey: String, performerID: String, performerName: String?) -> PerformerSetPlanner.History {
        persistence.load()?.history(exerciseKey: exerciseKey, performerID: performerID,
                                    performerName: performerName) ?? .empty
    }
}

/// The next outstanding planned turn: which exercise and which roster member (0 = Me).
public struct WatchPendingTurn: Equatable {
    public let exercise: Exercise
    public let performerIndex: Int
}

/// One logged set row for the Watch Today's sets / edit set screens (v4 022–024).
public struct WatchSessionSetRow: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let exerciseName: String
    public let performerName: String
    public let number: Int
    public let weightText: String
    public let reps: Int
    public let rpe: Double?
    public let isWarmup: Bool
    public let weightKg: Double

    public init(id: UUID, exerciseName: String, performerName: String, number: Int,
                weightText: String, reps: Int, rpe: Double?, isWarmup: Bool, weightKg: Double) {
        self.id = id
        self.exerciseName = exerciseName
        self.performerName = performerName
        self.number = number
        self.weightText = weightText
        self.reps = reps
        self.rpe = rpe
        self.isWarmup = isWarmup
        self.weightKg = weightKg
    }
}

/// Immutable identity of the set that just completed. Rest and achievement UI must
/// use this rather than the mutable next-set state, which may already have advanced.
public struct WatchLoggedSetContext: Equatable, Sendable {
    public let exerciseName: String
    public let weightKg: Double
    public let reps: Int

    public init(exerciseName: String, weightKg: Double, reps: Int) {
        self.exerciseName = exerciseName
        self.weightKg = weightKg
        self.reps = reps
    }
}

/// Persistence seam over `ModelContext` + `WorkoutRepository`, narrowed to
/// exactly what `WatchStrengthFlowModel` calls. Lets the flow model's ~1,100
/// lines of pure session logic type-check without SwiftData; `ModelContext`'s
/// conformance below is the same, unchanged Darwin behavior, just reached
/// through this seam instead of called directly.
public protocol WatchStrengthPersistence: AnyObject {
    func save() throws
    func deleteSession(_ session: WorkoutSession)
    func insertPerson(_ person: Person)
    func exactExercise(named name: String) -> Exercise?
    func findOrCreateExercise(named name: String) throws -> Exercise
    func findOrCreateExercise(named name: String, category: ExerciseCategory?,
                               primaryMuscles: [String], secondaryMuscles: [String]) throws -> Exercise
    func addSet(to session: WorkoutSession, exercise: Exercise, weightKg: Double, reps: Int,
                rpe: Double?, isWarmup: Bool, usesBodyweight: Bool, performedBy: Person?) throws -> SetEntry
    func removeExercise(_ exercise: Exercise, from session: WorkoutSession) throws -> Int
    func deleteSet(_ set: SetEntry) throws
    func findOrCreatePerson(named name: String) throws -> Person
    func createSession(title: String, partnerIDs: [String]) throws -> WorkoutSession
    func allPeople() throws -> [Person]
    func exerciseByID(_ id: UUID) -> Exercise?
}

#if canImport(SwiftData)
extension ModelContext: WatchStrengthPersistence {
    public func deleteSession(_ session: WorkoutSession) { delete(session) }
    public func insertPerson(_ person: Person) { insert(person) }

    public func exactExercise(named name: String) -> Exercise? {
        var exact = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
        exact.fetchLimit = 1
        return try? fetch(exact).first
    }

    public func findOrCreateExercise(named name: String) throws -> Exercise {
        try WorkoutRepository.findOrCreateExercise(named: name, in: self)
    }

    public func findOrCreateExercise(named name: String, category: ExerciseCategory?,
                                      primaryMuscles: [String], secondaryMuscles: [String]) throws -> Exercise {
        try WorkoutRepository.findOrCreateExercise(named: name, category: category,
                                                     primaryMuscles: primaryMuscles,
                                                     secondaryMuscles: secondaryMuscles, in: self)
    }

    public func addSet(to session: WorkoutSession, exercise: Exercise, weightKg: Double, reps: Int,
                        rpe: Double?, isWarmup: Bool, usesBodyweight: Bool, performedBy: Person?) throws -> SetEntry {
        try WorkoutRepository.addSet(to: session, exercise: exercise, weightKg: weightKg, reps: reps,
                                      rpe: rpe, isWarmup: isWarmup, usesBodyweight: usesBodyweight,
                                      performedBy: performedBy, in: self)
    }

    public func removeExercise(_ exercise: Exercise, from session: WorkoutSession) throws -> Int {
        try WorkoutRepository.removeExercise(exercise, from: session, in: self)
    }

    public func deleteSet(_ set: SetEntry) throws {
        try WorkoutRepository.deleteSet(set, in: self)
    }

    public func findOrCreatePerson(named name: String) throws -> Person {
        try WorkoutRepository.findOrCreatePerson(named: name, in: self)
    }

    public func createSession(title: String, partnerIDs: [String]) throws -> WorkoutSession {
        try WorkoutRepository.createSession(title: title, partnerIDs: partnerIDs, in: self)
    }

    public func allPeople() throws -> [Person] {
        try WorkoutRepository.allPeople(self)
    }

    public func exerciseByID(_ id: UUID) -> Exercise? {
        ExerciseCatalogSnapshot.exercise(id: id, in: self)
    }
}
#endif

@Observable
public final class WatchStrengthFlowModel {
    public enum Stage: Equatable {
        case idle
        case home
        case addExercise
        case keypad(Exercise)
        case partners
        case rest
        case warmup(TimeInterval)
        case cooldown(TimeInterval)
        case summary
        case discarded
    }

    public private(set) var stage: Stage = .home
    /// Why the Add Exercise stage is showing. The live-workout plus is Coach's
    /// Exercise; Find remains a separate, searchable entry point.
    public private(set) var addExerciseMode: WatchAddExerciseMode = .find
    public private(set) var session: WorkoutSession?
    public private(set) var exerciseList: [(exercise: Exercise, setCount: Int)] = []
    public private(set) var pendingExercises: [String] = []
    /// Suggested-exercise prescriptions waiting for the session to be created.
    private var pendingPrescriptions: [PlannedExercisePrescription] = []
    public var currentWeight: Double = 20
    public var currentReps: Double = 8
    public var effortMode: WatchEffortMode = .rpe
    public var effortValue: Double?
    public var isWarmupSet: Bool = false
    /// A drop set carries kindRaw = drop but stays outside warm-up accounting.
    public var isDropSet: Bool = false
    public private(set) var partners: [Person] = []
    /// Watch-local `Person.id` → phone identity (`owner` or phone UUID string).
    /// Partners absent here came from name-only starts and get a legacy identity.
    private var remoteIDsByLocalPersonID: [UUID: String] = [:]
    public private(set) var currentPerformerIndex: Int = 0
    /// Roster identity indexes (0 = Me, 1... = partners) in rotation order.
    /// Reordering here changes who lifts first and who follows without changing
    /// any performer's stable identity.
    public private(set) var performerRotation: [Int] = [0]
    public private(set) var restTimer: RestTimerModel
    public private(set) var cooldownTimerModel: RestTimerModel
    public private(set) var warmupTimerModel: RestTimerModel
    public private(set) var volume: Double = 0
    public private(set) var setCount: Int = 0
    public private(set) var exerciseCount: Int = 0
    /// Total planned working sets across every active performer, for the live
    /// Summary rings. Falls back to the completed count when nothing is planned.
    public var plannedWorkingSetTotal: Int {
        exerciseList.reduce(0) { total, item in
            total + performerIndices.reduce(0) { sum, performer in
                sum + plannedWorkingSets(for: item.exercise, performerIndex: performer).count
            }
        }
    }
    /// What the Set Card was pre-filled with (canonical kg / reps), so it can echo a change
    /// ("Log 100 × 4") and explain a planned value (watch redesign S1/S2/S5).
    public private(set) var prefillWeightKg: Double = 0
    public private(set) var prefillReps: Double = 0
    /// Set when the last logged set beat this lifter's previous best (watch redesign M2).
    public private(set) var lastLoggedSetWasPR = false
    /// PRs logged in this workout (F1 review).
    public private(set) var personalRecordCount = 0
    /// The id of the most recently logged set (Quick Talk "undo").
    public private(set) var lastLoggedSetID: UUID?
    /// Frozen when a set is saved, before the flow selects the next turn.
    public private(set) var lastLoggedSetContext: WatchLoggedSetContext?
    /// The user's PR rule and 1RM formula (Settings), so the watch's PR moment agrees with Progress.
    public var prRule: PRRule = SettingsDefault.prRule
    public var prFormula: OneRepMaxFormula = SettingsDefault.oneRepMaxFormula

    /// The exercise most recently added from Add Exercise; the Plan page shows
    /// it as an accessible confirmation until the user dismisses it.
    public var lastAddedExerciseName: String?
    /// Persistence seam (tests inject a failing save).
    var saveHandler: (WatchStrengthPersistence) throws -> Void = { try $0.save() }

    public var discardPayload: [String: Any]?
    public var lastSyncPayload: [String: Any]?
    public var lastPerformedByName: String?

    public let unit: MeasurementUnitPreference
    /// Whether the set-entry card exposes the optional RPE/RIR row. Captured
    /// from the athlete's setting when the workout starts; hidden by default.
    public let showsEffort: Bool
    let cooldownDefault: Int
    let warmupDefault: Int
    let restDefault: Int
    /// The workout-wide ladder a fresh Watch session starts with. `nil` keeps a
    /// bare test/legacy model on its historical no-plan behavior.
    let defaultRepScheme: [Int]?
    /// Bumped when the workout ladder changes so the Plan page can refresh its
    /// cached progress rings without waiting for a set to be logged.
    public private(set) var repSchemeRevision = 0
    private let context: WatchStrengthPersistence
    private(set) var exercisePendingAfterRest: Exercise?
    /// The card whose values `prepareLogSet` filled, so rest can preserve a
    /// Crown-adjusted next weight instead of recomputing it away.
    private var preparedExerciseID: UUID?

    /// Set when "Last Set" logs the final set of the whole plan; the watch asks Done / Keep going.
    public var allExercisesCompletePrompt = false
    private var planPayload: WatchPlanPayload?

    /// In-memory name → Exercise catalog, loaded once per flow so the per-tap
    /// path never refetches the full exercise table (~900 seeded rows — the
    /// dominant per-tap cost on the watch CPU). `findOrCreateExercise` is only
    /// hit on a cache miss (custom exercises, first-seen names).
    /// Exercises resolved by exact name during this workout.
    private var exerciseCache: [String: Exercise] = [:]

    /// Prior sets are memoized per exercise + lifter. Partner histories must not
    /// reuse the owner's cache entry or all lifters appear lumped together.
    private var priorSetsByExerciseAndPerformer: [String: [SetEntry]] = [:]

    /// Read-only phone-synced owner history; nil means local Watch history only.
    private let setDefaultHistory: WatchSetDefaultHistoryProviding?

    public init(context: WatchStrengthPersistence, unit: MeasurementUnitPreference = .kilograms,
                cooldownDefault: Int = 5, restDefault: Int = 90, warmupDefault: Int = 0,
                setDefaultHistory: WatchSetDefaultHistoryProviding? = nil,
                defaultRepScheme: [Int]? = nil,
                showsEffort: Bool = false) {
        self.context = context
        self.setDefaultHistory = setDefaultHistory
        self.unit = unit
        self.showsEffort = showsEffort
        self.cooldownDefault = cooldownDefault
        self.warmupDefault = warmupDefault
        self.restDefault = restDefault
        self.defaultRepScheme = defaultRepScheme
        self.restTimer = RestTimerModel()
        self.cooldownTimerModel = RestTimerModel()
        self.warmupTimerModel = RestTimerModel()
    }

    public func start(resuming existingSession: WorkoutSession? = nil,
                      title: String = "Strength",
                      plannedExerciseNames: [String] = [],
                      repLadder: [Int] = [],
                      planKey: String? = nil,
                      planPayload: WatchPlanPayload? = nil,
                      initialPartnerNames: [String] = [],
                      createSession: Bool = false,
                      scheduledWorkoutID: UUID? = nil,
                      occurrenceDayKey: String? = nil) {
        priorSetsByExerciseAndPerformer.removeAll()
        exerciseCache = [:]
        self.planPayload = planPayload
        let payloadStrength = planPayload?.strength
        let effectiveNames = plannedExerciseNames.isEmpty
            ? (payloadStrength?.exerciseNames ?? [])
            : plannedExerciseNames
        let effectiveRepLadder = repLadder.isEmpty
            ? (payloadStrength?.repLadder ?? [])
            : repLadder
        if let existingSession {
            session = existingSession
            hydratePartners(from: existingSession)
        } else if createSession, session == nil {
            loadInitialPartners(initialPartnerNames, performers: payloadStrength?.performers)
            beginSession(title: title)
        } else if partners.isEmpty {
            loadInitialPartners(initialPartnerNames, performers: payloadStrength?.performers)
        }
        if let session {
            if !effectiveNames.isEmpty {
                for name in effectiveNames {
                    let resolved = resolvedExerciseName(name)
                    guard !resolved.isEmpty,
                          !session.plannedExerciseNames.contains(where: { $0.compare(resolved, options: .caseInsensitive) == .orderedSame }) else {
                        continue
                    }
                    session.plannedExerciseNames.append(resolved)
                }
            }
            if !effectiveRepLadder.isEmpty {
                session.plannedRepLadder = effectiveRepLadder
            }
            if let planKey {
                session.planKey = planKey
            }
            if let planPayload {
                session.planSessionID = planPayload.planSessionID
                if let prescriptions = planPayload.strength?.prescriptions,
                   !prescriptions.isEmpty {
                    session.setPlannedPrescriptionsPreservingExerciseNames(prescriptions)
                }
            }
            if let scheduledWorkoutID {
                session.scheduledWorkoutID = scheduledWorkoutID
            }
            if let occurrenceDayKey {
                session.scheduledOccurrenceDayKey = occurrenceDayKey
            }
            // A new Watch workout inherits the phone/history default unless the
            // launch already carried an explicit ladder or prescription.
            if session.plannedRepLadder.isEmpty,
               let defaultRepScheme,
               WorkoutRepScheme.isValid(defaultRepScheme) {
                session.plannedRepLadder = WorkoutRepScheme.used(by: session) ?? defaultRepScheme
            }
            try? context.save()
        } else {
            for name in effectiveNames {
                let resolved = resolvedExerciseName(name)
                guard !resolved.isEmpty,
                      !pendingExercises.contains(where: { $0.compare(resolved, options: .caseInsensitive) == .orderedSame }) else {
                    continue
                }
                pendingExercises.append(resolved)
            }
        }
        stage = .home
        refreshExerciseList()
    }

    // MARK: - Cached lookups (watch latency: never refetch the full table per tap)

    private func exercise(named name: String) -> Exercise? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        if let cached = exerciseCache[key] { return cached }
        // One exact-name row. The first lookup of every workout used to load
        // the whole ~900-exercise catalog on the Watch's main thread.
        if let match = context.exactExercise(named: key) {
            exerciseCache[key] = match
            return match
        }
        guard let resolved = try? context.findOrCreateExercise(named: key) else {
            return nil
        }
        exerciseCache[resolved.name] = resolved
        return resolved
    }

    func priorSets(for exercise: Exercise) -> [SetEntry] {
        let performer = currentPerformer
        let key = exercise.id.uuidString + "|" + (performer?.id.uuidString ?? "owner")
        if let cached = priorSetsByExerciseAndPerformer[key] { return cached }
        let sets = WorkoutRepository.lastTimeSets(for: exercise,
                                                  performedBy: performer,
                                                  excluding: session)
        priorSetsByExerciseAndPerformer[key] = sets
        return sets
    }

    private func repLadders(from prior: [SetEntry]) -> [[Int]] {
        let working = prior.filter { !$0.isWarmup }
        let grouped = Dictionary(grouping: working) { $0.session?.id ?? UUID() }
        return Array(grouped.values)
            .sorted { ($0.first?.session?.date ?? .distantPast) < ($1.first?.session?.date ?? .distantPast) }
            .map { $0.sorted { $0.order < $1.order }.map(\.reps) }
    }

    public func goToAddExercise(mode: WatchAddExerciseMode = .find) {
        lastAddedExerciseName = nil
        addExerciseMode = mode
        stage = .addExercise
    }

    /// Names already in the workout, for the Add Exercise "Suggested" row and
    /// any other suggestion surface that must never repeat an exercise.
    public var suggestionActiveExerciseNames: [String] {
        guard let session else { return exerciseList.map(\.exercise.name) }
        return session.plannedExerciseNames + session.exercisesInOrder.map(\.name)
    }

    /// Completed sets in the active workout, used to credit volume before the
    /// single-exercise suggestion is calculated.
    public var suggestionActiveWorkingSets: [WatchSuggestionSet] {
        (session?.orderedSets ?? []).compactMap { set in
            guard let name = set.exercise?.name else { return nil }
            return WatchSuggestionSet(exerciseName: name, isWarmup: set.isWarmup)
        }
    }

    /// Resolves a free-form name (Quick Talk, aliases) and adds it. A name that
    /// resolves to nothing is `.unavailable` and leaves the workout untouched.
    @discardableResult
    public func addExercise(named name: String) -> WatchExerciseAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let exercise = exercise(named: trimmed) else {
            return .unavailable(name: trimmed)
        }
        return addResolvedExercise(exercise)
    }

    /// Adds a picker row by catalog id. A stale id (catalog refreshed since the
    /// row was drawn) is `.unavailable`; no exercise is ever created here.
    @discardableResult
    public func addExercise(id: UUID, named name: String) -> WatchExerciseAddResult {
        guard let exercise = context.exerciseByID(id) else {
            return .unavailable(name: name)
        }
        exerciseCache[exercise.name] = exercise
        return addResolvedExercise(exercise)
    }

    /// Adds a verified catalog exercise from a suggestion and attaches the
    /// suggested set/rep prescription (matching the phone's
    /// `addSuggestedExercise`). Never creates or adds by an unverified name.
    @discardableResult
    public func addSuggestedExercise(id: UUID, name: String, sets: Int,
                                     repRange: ClosedRange<Int>) -> WatchExerciseAddResult {
        guard let exercise = context.exerciseByID(id) else {
            return .unavailable(name: name)
        }
        exerciseCache[exercise.name] = exercise
        let prescription = PlannedExercisePrescription(
            exerciseName: exercise.name,
            sets: (0..<max(1, sets)).map { _ in
                PlannedSetPrescription(targetReps: repRange.lowerBound, targetWeightKg: nil)
            })
        return addResolvedExercise(exercise, prescription: prescription)
    }

    /// Creates a named exercise from the watch's compact muscle-group pills, then
    /// adds it to the current workout exactly like a built-in search result.
    @discardableResult
    public func createAndAddExercise(named name: String, muscleGroups: Set<MuscleGroup>) -> WatchExerciseAddResult {
        createAndAddExercise(named: name, attribution: .init(primary: muscleGroups))
    }

    @discardableResult
    public func createAndAddExercise(named name: String,
                                     attribution: WatchCustomExerciseMuscleAttribution) -> WatchExerciseAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, attribution.hasPrimaryMuscle,
              let exercise = try? context.findOrCreateExercise(
                named: trimmed,
                category: WatchCustomExerciseDefinition.category(for: attribution.primary),
                primaryMuscles: attribution.primaryIDs,
                secondaryMuscles: attribution.secondaryIDs
              ) else { return .unavailable(name: trimmed) }
        exerciseCache[exercise.name] = exercise
        return addResolvedExercise(exercise)
    }

    @discardableResult
    public func addCustomExercise(named name: String, muscleGroups: Set<MuscleGroup>) -> Exercise? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard case .added = createAndAddExercise(named: trimmed, muscleGroups: muscleGroups) else { return nil }
        return exerciseCache[trimmed] ?? exercise(named: trimmed)
    }

    @discardableResult
    private func addResolvedExercise(_ exercise: Exercise,
                                     prescription: PlannedExercisePrescription? = nil) -> WatchExerciseAddResult {
        let resolved = exercise.name
        func matches(_ other: String) -> Bool { other.compare(resolved, options: .caseInsensitive) == .orderedSame }
        let present = session.map { $0.plannedExerciseNames.contains(where: matches) }
            ?? pendingExercises.contains(where: matches)
        guard !present else { return .alreadyPresent(name: resolved) }

        let prescription = prescription
            ?? WatchStrengthPreviewSetup.customDefaultPrescription(for: resolved, payload: planPayload)
        let priorPrescriptions = session?.plannedPrescriptions ?? []
        let priorNames = session?.plannedExerciseNames ?? []
        if let session {
            session.plannedExerciseNames.append(resolved)
            if let prescription,
               !priorPrescriptions.contains(where: { matches($0.exerciseName) }) {
                session.setPlannedPrescriptionsPreservingExerciseNames(
                    priorPrescriptions + [prescription])
            }
        } else {
            pendingExercises.append(resolved)
            if let prescription { pendingPrescriptions.append(prescription) }
        }
        do {
            try saveHandler(context)
        } catch {
            // Undo only what this call appended; unrelated context changes stay.
            if let session {
                // Restore prescriptions first: its setter rewrites the legacy
                // name projection, so the snapshot has to be applied last.
                session.plannedPrescriptions = priorPrescriptions
                session.plannedExerciseNames = priorNames
            } else if let i = pendingExercises.lastIndex(where: matches) {
                pendingExercises.remove(at: i)
                pendingPrescriptions.removeAll { matches($0.exerciseName) }
            }
            stage = .addExercise
            refreshExerciseList()
            return .saveFailed(name: resolved)
        }
        lastAddedExerciseName = resolved
        stage = .home
        refreshExerciseList()
        return .added(name: resolved)
    }

    /// The ladder the Watch picker shows for this workout.
    public var currentRepScheme: [Int] {
        WorkoutRepScheme.effective(for: session)
    }

    /// Change the workout default. Started exercises keep their own scheme;
    /// unstarted exercises (and the next added one) follow the new ladder.
    public func setRepScheme(_ reps: [Int]) {
        guard let session, WorkoutRepScheme.apply(reps, to: session) else { return }
        try? context.save()
        repSchemeRevision &+= 1
    }

    public func startLogSet(for exercise: Exercise) {
        isWarmupSet = false
        isDropSet = false
        effortMode = .rpe
        effortValue = nil
        prepareLogSet(for: exercise)
        stage = .keypad(exercise)
    }

    /// Resolves the next set's values without changing stage. The rest screen
    /// calls this after a log so it can show — and Crown-edit — the next load
    /// before rest ends, and `finishRest` preserves that edit.
    func prepareLogSet(for exercise: Exercise) {
        // Same resolver as the phone's set editor so set 1, 2, 3… default
        // identically: explicit plan → current-session load → exact-rep history
        // → prior history. Exact loads are preserved (cable stacks use decimals).
        let performerID: UUID? = currentPerformer?.isMe == true ? nil : currentPerformer?.id
        let logged = (session?.orderedSets ?? [])
            .filter { $0.exercise?.id == exercise.id && !$0.isWarmup && belongsToCurrentPerformer($0) }
            .sorted { $0.order < $1.order }
        let prior = priorSets(for: exercise).filter(belongsToCurrentPerformer)
        var ladders = repLadders(from: prior)
        var history = PerformerSetPlanner.History(
            repsLoggedThisSession: logged.map(\.reps),
            repLadders: ladders,
            firstWorkingWeightKg: prior.first { !$0.isWarmup && $0.weight > 0 }?.weight,
            lastWeightThisSessionKg: logged.last?.weight,
            weightSamples: prior.filter { !$0.isWarmup }.map { SetSample.from($0) },
            lastPriorWorkingSet: prior.last { !$0.isWarmup && $0.reps > 0 }.map(SetSample.from)
        )
        // The phone's synced snapshot for the selected performer is the authoritative
        // historical source when it has newer data; a later Watch-local set takes
        // precedence. Matched by remote id when known, else by display name as a
        // fallback for partners the Watch has no phone-linked id for yet (added by
        // typed name, or a name-only session start) — never for the owner, who always
        // matches by the fixed "owner" id. A partner never reads owner rows. Current-
        // session values are layered on separately.
        if let provider = setDefaultHistory {
            let active = activePerformer
            let synced = provider.history(
                exerciseKey: WatchSetDefaultSnapshot.canonicalKey(exercise.name),
                performerID: active.remoteID,
                performerName: active.localPerson == nil ? nil : active.displayName)
            let localIsNewer = history.lastPriorWorkingSet.map { local in
                synced.lastPriorWorkingSet.map { local.date > $0.date } ?? true
            } ?? false
            let hasSyncedHistory = !synced.repLadders.isEmpty || !synced.weightSamples.isEmpty
                || synced.firstWorkingWeightKg != nil || !synced.generalRepLadders.isEmpty
            if !localIsNewer && hasSyncedHistory {
                history = synced
                history.repsLoggedThisSession = logged.map(\.reps)
                history.lastWeightThisSessionKg = logged.last?.weight
                ladders = synced.repLadders
            }
        }
        if history.lastWeightThisSessionKg == nil, let session,
           let last = SessionViewModel.lastSessionWeight(session: session, exercise: exercise,
                                                         performerID: performerID) {
            history.lastWeightThisSessionKg = last
        }
        let context = session.map { SessionViewModel.ownerPlanContext(session: $0, exerciseName: exercise.name) }
        let explicitPlan = session?.explicitPlannedSets(forPerformerID: performerID,
                                                        exerciseName: exercise.name)
        let resolved = PerformerSetPlanner.resolve(
            setIndex: logged.count,
            performerPlan: explicitPlan,
            ownerPlan: context?.ownerPlan ?? [],
            // The workout-wide Rep Scheme outranks old history for reps; a
            // movement with an explicit plan already carries its own ladder.
            ownerLadder: context?.ownerLadder
                ?? session.flatMap { SessionViewModel.effectiveLadder(session: $0) },
            isOwner: performerID == nil,
            history: history)
        let prescribed = (session.map { SessionViewModel.isPrescribedMovement(exercise.name, session: $0) } == true)
            ? (session?.prescribedLoadKg ?? 0)
            : 0
        // The "Last time 80 × 8" toast is built from the local prior working
        // set. With no explicit plan the first set must open with those exact
        // numbers; a synced/estimated history default was producing 80 × 6.
        let localLastWorking = prior.last { !$0.isWarmup && $0.reps > 0 }
        let usesWorkoutScheme = !(session?.plannedRepLadder.isEmpty ?? true)
        if logged.isEmpty, explicitPlan == nil, !usesWorkoutScheme, let last = localLastWorking {
            // Legacy/no-scheme behavior: repeat the exact previous reps.
            currentReps = Double(last.reps)
            currentWeight = last.effectiveLoadKg
        } else {
            currentReps = Double(session.flatMap { WorkoutEntryPreference.reps(in: $0, performerID: performerID) } ?? resolved.reps)
            if let weight = history.lastWeightThisSessionKg ?? resolved.weightKg {
                currentWeight = weight
            } else if prescribed > 0 {
                currentWeight = prescribed
            } else if SessionViewModel.isBodyweight(exercise) || SessionViewModel.isNonWeighted(exercise) {
                // A new bodyweight movement must start as BW, never with the generic
                // barbell fallback. A previously logged added load still wins above.
                currentWeight = 0
            } else {
                currentWeight = unit == .pounds ? WorkoutMath.canonical(45, from: .pounds) : 20
            }
        }
        prefillWeightKg = currentWeight
        prefillReps = currentReps
        preparedExerciseID = exercise.id
    }

    /// Enter a card whose values were already prepared for rest. Keeps a Crown
    /// weight edit made on the rest screen.
    private func beginPreparedSet(_ exercise: Exercise) {
        isWarmupSet = false
        isDropSet = false
        effortMode = .rpe
        effortValue = nil
        stage = .keypad(exercise)
    }

    public func toggleWarmup() {
        isWarmupSet.toggle()
        if isWarmupSet { isDropSet = false }
    }

    public func toggleDropSet() {
        isDropSet.toggle()
        if isDropSet { isWarmupSet = false }
    }

    public func goToPartners() { stage = .partners }

    public func goBackToHome() { stage = .home }

    /// The movement the rest screen is preparing for. It remains available while
    /// the stage is `.rest`, unlike `currentExerciseName` which is card-only.
    public var restExercise: Exercise? { exercisePendingAfterRest }

    public func logSet() -> SetEntry? {
        guard case .keypad = stage else { return nil }
        let set = logCurrentSet(forceFinish: false)
        // The completion prompt is gated by real remaining work across every
        // exercise and lifter, never by a zero-rest hand-off clearing the
        // pending exercise.
        allExercisesCompletePrompt = set != nil && allPlannedWorkComplete
        return set
    }

    /// Logs the set, rests, then moves on to the next exercise instead of returning here.
    public func logLastSet() -> SetEntry? {
        let set = logCurrentSet(forceFinish: true)
        let hasNextCard: Bool
        if case .keypad = stage { hasNextCard = true } else { hasNextCard = false }
        let complete = allPlannedWorkComplete || !hasAnyPlannedWorkingSet
        allExercisesCompletePrompt = set != nil && complete && !hasNextCard
        return set
    }

    /// True when the workout actually has planned working sets and every
    /// exercise has none outstanding for every active performer.
    public var allPlannedWorkComplete: Bool {
        guard session != nil, !exerciseList.isEmpty, hasAnyPlannedWorkingSet else { return false }
        return exerciseList.allSatisfy { item in
            performerIndices.allSatisfy {
                !hasOutstandingWorkingSet(for: item.exercise, performerIndex: $0)
            }
        }
    }

    private var hasAnyPlannedWorkingSet: Bool {
        exerciseList.contains { item in
            performerIndices.contains {
                !plannedWorkingSets(for: item.exercise, performerIndex: $0).isEmpty
            }
        }
    }

    /// True when the card is on the final planned working set of its exercise.
    public func isLastPlannedSet(of exercise: Exercise) -> Bool {
        let planned = plannedWorkingSets(for: exercise).count
        return planned > 0 && !isWarmupSet && completedWorkingSets(for: exercise) + 1 >= planned
    }

    /// The first exercise (other than `excluding`) that still has planned sets
    /// to do for ANY active performer.
    public func nextExercise(excluding current: Exercise? = nil) -> Exercise? {
        exerciseList.map(\.exercise).first { exercise in
            if exercise.id == current?.id { return false }
            if performerIndices.contains(where: { hasOutstandingWorkingSet(for: exercise, performerIndex: $0) }) {
                return true
            }
            let noPlan = performerIndices.allSatisfy { plannedWorkingSets(for: exercise, performerIndex: $0).isEmpty }
            return noPlan && (exerciseList.first { $0.exercise.id == exercise.id }?.setCount ?? 0) == 0
        }
    }

    /// Roster indices: 0 = Me, 1... = partners.
    var performerIndices: [Int] { Array(0...partners.count) }

    private func person(atPerformerIndex index: Int) -> Person? {
        index > 0 && index <= partners.count ? partners[index - 1] : nil
    }

    /// True when the performer still owes a planned working set on the exercise.
    public func hasOutstandingWorkingSet(for exercise: Exercise, performerIndex: Int) -> Bool {
        let planned = plannedWorkingSets(for: exercise, performerIndex: performerIndex).count
        return planned > 0 && completedWorkingSets(for: exercise, performerIndex: performerIndex) < planned
    }

    /// The next performer with planned work outstanding on `exercise`, following
    /// the user's rotation order from the performer who just logged.
    public func nextPendingTurn(afterLoggedBy performerIndex: Int, on exercise: Exercise) -> WatchPendingTurn? {
        let order = normalizedPerformerRotation()
        guard !order.isEmpty else { return nil }
        let start = order.firstIndex(of: performerIndex) ?? (order.count - 1)
        for step in 1...order.count {
            let index = order[(start + step) % order.count]
            if hasOutstandingWorkingSet(for: exercise, performerIndex: index) {
                return WatchPendingTurn(exercise: exercise, performerIndex: index)
            }
        }
        return nil
    }

    private func logCurrentSet(forceFinish: Bool) -> SetEntry? {
        guard case .keypad(let exercise) = stage else { return nil }

        ensureSession()
        guard let session else { return nil }

        do {
            let performer = currentPerformer
            let entry = SessionViewModel.normalizedSetEntry(
                exercise: exercise, requestedWeightKg: currentWeight, requestedUsesBodyweight: false)
            let priorOwnerSamples = (exercise.sets ?? [])
                .filter { $0.session?.id != session.id && $0.isOwnerSet }
                .map { SetSample.from($0) }
            let earlierOwnerSamples = (exercise.sets ?? [])
                .filter { $0.session?.id == session.id && $0.isOwnerSet }
                .sorted { $0.order < $1.order }
                .map { SetSample.from($0) }
            let isOwnerBeforeSave = performer == nil || performer?.isMe == true
            let isPRBeforeSave = isOwnerBeforeSave && !isWarmupSet && PRCalculator.isNewPR(
                candidate: SetSample(weight: entry.weightKg, reps: Int(currentReps), isWarmup: false),
                previous: priorOwnerSamples + earlierOwnerSamples,
                rule: prRule, formula: prFormula)

            if !isWarmupSet, Int(currentReps) != Int(prefillReps) {
                WorkoutEntryPreference.setReps(Int(currentReps), in: session,
                                               performerID: performer?.isMe == true ? nil : performer?.id)
            }
            let set = try context.addSet(
                to: session, exercise: exercise, weightKg: entry.weightKg,
                reps: Int(currentReps), rpe: resolvedEffortRPE, isWarmup: isWarmupSet,
                usesBodyweight: entry.usesBodyweight,
                performedBy: performer?.isMe == true ? nil : performer
            )
            if isDropSet, !isWarmupSet {
                set.kindRaw = SetKind.drop.rawValue
                try? context.save()
            }

            let isOwner = set.isOwnerSet
            lastLoggedSetID = set.id
            lastLoggedSetContext = WatchLoggedSetContext(exerciseName: exercise.name,
                                                         weightKg: set.effectiveLoadKg,
                                                         reps: set.reps)
            lastLoggedSetWasPR = isPRBeforeSave
            if lastLoggedSetWasPR { personalRecordCount += 1 }
            syncLogSet(session: session, exercise: exercise, set: set)
            let loggedPerformerIndex = currentPerformerIndex
            if isOwner, !isWarmupSet {
                volume += WorkoutMath.volume(weight: set.effectiveLoadKg, reps: set.reps)
                setCount += 1
            }
            updateExerciseListAfterLogging(exercise)
            do {
                let hasPlan = performerIndices.contains {
                    !plannedWorkingSets(for: exercise, performerIndex: $0).isEmpty
                }
                if let turn = nextPendingTurn(afterLoggedBy: loggedPerformerIndex, on: exercise) {
                    // Another lifter (or this one) still owes planned work here.
                    currentPerformerIndex = turn.performerIndex
                    exercisePendingAfterRest = turn.exercise
                } else if forceFinish || hasPlan {
                    if !partners.isEmpty { advancePerformer() }
                    let next = nextExercise(excluding: exercise)
                    exercisePendingAfterRest = next
                    if let next, !hasOutstandingWorkingSet(for: next, performerIndex: currentPerformerIndex),
                       let owner = performerIndices.first(where: { hasOutstandingWorkingSet(for: next, performerIndex: $0) }) {
                        currentPerformerIndex = owner
                    }
                } else {
                    if !partners.isEmpty { advancePerformer() }
                    exercisePendingAfterRest = exercise
                }
                // Issue #49: the user's chosen default rest always wins over a
                // coach-generated per-set rest, matching the phone's rest timer.
                plannedRestApplied = false
                let next = exercisePendingAfterRest
                if let next { prepareLogSet(for: next) }
                let rest = PartnerRestPolicy.restSeconds(
                    base: restDefault,
                    loggedIndex: loggedPerformerIndex,
                    nextIndex: next == nil ? nil : currentPerformerIndex,
                    sameExercise: next?.id == exercise.id)
                if rest > 0 {
                    restTimer.start(seconds: rest)
                    stage = .rest
                } else if let next {
                    // Hand-off: straight to the next lifter's set card. The
                    // logged-check moment still fires from `lastLoggedSetID`.
                    exercisePendingAfterRest = nil
                    beginPreparedSet(next)
                } else {
                    stage = .home
                }
            }
            return set
        } catch {
            return nil
        }
    }

    public func finishRest() {
        restTimer.skip()
        guard let exercise = exercisePendingAfterRest else {
            stage = .home
            return
        }
        exercisePendingAfterRest = nil
        if preparedExerciseID == exercise.id {
            beginPreparedSet(exercise)
        } else {
            startLogSet(for: exercise)
        }
    }

    public func addRestTime(_ seconds: Int) { restTimer.add(seconds) }

    /// Quick Talk "rest two minutes": restart the rest timer at a spoken length.
    public func startRest(seconds: Int) {
        restTimer.start(seconds: max(5, seconds))
        if stage != .rest, case .keypad(let exercise) = stage { exercisePendingAfterRest = exercise }
        stage = .rest
    }

    @discardableResult
    public func deleteExercise(_ exercise: Exercise) -> [String: Any]? {
        WatchLocalHistoryMutation.notify()
        if let session {
            do {
                _ = try context.removeExercise(exercise, from: session)
                refreshExerciseList()
                recomputeTotals()
                let payload: [String: Any] = [
                    "action": "delete_exercise",
                    "session_id": session.id.uuidString,
                    "exercise": exercise.name,
                    "timestamp": Date().timeIntervalSince1970,
                ]
                lastSyncPayload = payload
                return payload
            } catch {
                return nil
            }
        } else {
            pendingExercises.removeAll {
                $0.compare(exercise.name, options: .caseInsensitive) == .orderedSame
            }
            refreshExerciseList()
            return nil
        }
    }

    @discardableResult
    public func deleteCurrentExercise() -> [String: Any]? {
        guard case .keypad(let exercise) = stage else { return nil }
        let payload = deleteExercise(exercise)
        stage = .home
        return payload
    }

    @discardableResult
    public func deleteSet(id setID: UUID) -> [String: Any]? {
        WatchLocalHistoryMutation.notify()
        guard let session,
              let set = session.orderedSets.first(where: { $0.id == setID }) else { return nil }
        do {
            try context.deleteSet(set)
            refreshExerciseList()
            recomputeTotals()
            let payload: [String: Any] = [
                "action": "delete_set",
                "session_id": session.id.uuidString,
                "set_id": setID.uuidString,
                "timestamp": Date().timeIntervalSince1970,
            ]
            lastSyncPayload = payload
            return payload
        } catch {
            return nil
        }
    }

    /// Chronological rows for today's logged sets, with independent working
    /// numbering per exercise and performer.
    public func sessionSetRows() -> [WatchSessionSetRow] {
        guard let session else { return [] }
        var counters: [String: Int] = [:]
        return session.orderedSets.sorted { $0.order < $1.order }.map { set in
            let name = set.exercise?.name ?? set.exerciseNameSnapshot ?? ""
            let performer = set.performedBy?.name ?? String(localized: "Me")
            let key = name.lowercased() + "|" + performer.lowercased()
            let number: Int
            if set.isWarmup {
                number = 0
            } else {
                counters[key, default: 0] += 1
                number = counters[key] ?? 1
            }
            return WatchSessionSetRow(
                id: set.id, exerciseName: name, performerName: performer,
                number: number,
                weightText: Format.weightValue(set.effectiveLoadKg, unit: unit, decimals: 1),
                reps: set.reps, rpe: set.rpe, isWarmup: set.isWarmup,
                weightKg: set.effectiveLoadKg)
        }
    }

    /// Update one already-logged set in place, keeping its identity and order.
    public func updateSet(id setID: UUID, weightKg: Double, reps: Int) -> [String: Any]? {
        guard let session,
              let set = session.orderedSets.first(where: { $0.id == setID }),
              reps > 0 else { return nil }
        set.weight = weightKg
        set.reps = reps
        set.updatedAt = Date()
        session.updatedAt = Date()
        try? context.save()
        refreshExerciseList()
        recomputeTotals()
        let payload: [String: Any] = [
            "action": "update_set",
            "session_id": session.id.uuidString,
            "set_id": setID.uuidString,
            "weight": weightKg,
            "reps": reps,
            "timestamp": Date().timeIntervalSince1970,
        ]
        lastSyncPayload = payload
        return payload
    }

    /// Undo the most recently logged set and reopen its exercise card.
    public func undoLastLoggedSet() -> [String: Any]? {
        guard let setID = lastLoggedSetID,
              let payload = deleteSet(id: setID) else { return nil }
        if let name = lastLoggedSetContext?.exerciseName,
           let exercise = plannedExercise(named: name) {
            exercisePendingAfterRest = nil
            startLogSet(for: exercise)
        }
        return payload
    }

    public func finish() {
        if session == nil {
            stage = .discarded
            return
        }
        if let session, session.orderedSets.isEmpty {
            context.deleteSession(session)
            try? context.save()
            self.session = nil
            stage = .discarded
            return
        }
        stage = .cooldown(TimeInterval(cooldownDefault * 60))
        cooldownTimerModel.start(seconds: cooldownDefault * 60)
    }

    /// Opens the optional warm-up countdown before the first set. No-op when the
    /// warm-up length is 0 or a session is already under way.
    @discardableResult
    public func beginWarmup() -> Bool {
        guard warmupDefault > 0, session?.orderedSets.isEmpty ?? true else { return false }
        stage = .warmup(TimeInterval(warmupDefault * 60))
        warmupTimerModel.start(seconds: warmupDefault * 60)
        return true
    }

    /// Ends the warm-up (finished or skipped), recording the time actually used.
    public func endWarmup() {
        guard case .warmup = stage else { return }
        let used = max(0, TimeInterval(warmupDefault * 60) - TimeInterval(warmupTimerModel.remaining))
        session?.warmupSeconds = used
        try? context.save()
        warmupTimerModel.start(seconds: 0)
        stage = .home
    }

    public func skipCooldown() {
        completeSession(cooldown: 0)
        stage = .summary
    }

    public func completeCooldown() {
        let remaining = TimeInterval(cooldownTimerModel.remaining)
        completeSession(cooldown: max(0, TimeInterval(cooldownDefault * 60) - remaining))
        stage = .summary
    }

    public func cancel() {
        WatchLocalHistoryMutation.notify()
        if let session {
            let syncSets = !(session.sets ?? []).isEmpty
            let provenance = WatchScheduledOccurrenceProvenance(workoutSession: session)
            context.deleteSession(session)
            try? context.save()
            if syncSets {
                var payload: [String: Any] = ["action": "discard_session", "session_id": session.id.uuidString]
                if let provenance { payload.merge(provenance.userInfoFields) { _, new in new } }
                discardPayload = payload
            } else {
                discardPayload = nil
            }
        }
        session = nil
        stage = .discarded
    }

    public func addPartner(named name: String) {
        do {
            let person = try context.findOrCreatePerson(named: name)
            let wasPresent = partners.contains(where: { $0.id == person.id })
            if !wasPresent {
                partners.append(person)
            }
            session?.activePartnerIDs = partners.map { $0.id.uuidString }
            try? context.save()
            if !wasPresent {
                performerRotation = normalizedPerformerRotation()
            }
        } catch {}
    }

    public func removePartner(at index: Int) {
        guard index < partners.count else { return }
        let removedPerformerIndex = index + 1
        partners.remove(at: index)
        session?.activePartnerIDs = partners.map { $0.id.uuidString }
        try? context.save()
        performerRotation = performerRotation
            .filter { $0 != removedPerformerIndex }
            .map { $0 > removedPerformerIndex ? $0 - 1 : $0 }
        if currentPerformerIndex == removedPerformerIndex {
            currentPerformerIndex = 0
        } else if currentPerformerIndex > removedPerformerIndex {
            currentPerformerIndex -= 1
        } else if currentPerformerIndex > partners.count {
            currentPerformerIndex = 0
        }
        performerRotation = normalizedPerformerRotation()
    }

    public func selectPerformer(at index: Int) {
        currentPerformerIndex = min(max(0, index), partners.count)
    }

    /// Moves a performer within the rotation. Moving someone to the front also
    /// makes them the current lifter; moving the first lifter later hands the
    /// first turn to the new leader.
    @discardableResult
    public func movePerformerAtRotationOffset(_ offset: Int, to destination: Int) -> Bool {
        var rotation = normalizedPerformerRotation()
        guard rotation.indices.contains(offset), rotation.indices.contains(destination),
              offset != destination else { return false }
        let moved = rotation.remove(at: offset)
        rotation.insert(moved, at: destination)
        performerRotation = rotation
        if destination == 0 {
            currentPerformerIndex = moved
        } else if currentPerformerIndex == moved, offset == 0 {
            currentPerformerIndex = rotation[0]
        }
        return true
    }

    @discardableResult
    public func movePerformerAtRotationOffset(_ offset: Int, by delta: Int) -> Bool {
        movePerformerAtRotationOffset(offset, to: offset + delta)
    }

    /// Moves the named performer (or "Me") to the front and starts the rotation with them.
    @discardableResult
    public func startWithPerformer(named name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let option = performerOptions.first(where: {
                  $0.isMe ? trimmed.caseInsensitiveCompare("Me") == .orderedSame
                          : $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
              }) else { return false }
        var rotation = normalizedPerformerRotation()
        guard let offset = rotation.firstIndex(of: option.index) else { return false }
        guard offset != 0 else {
            currentPerformerIndex = option.index
            return true
        }
        rotation.remove(at: offset)
        rotation.insert(option.index, at: 0)
        performerRotation = rotation
        currentPerformerIndex = option.index
        return true
    }

    /// Sets the rotation explicitly using roster identity indexes; ignores
    /// duplicates or out-of-range entries and appends any missing performers.
    public func setPerformerRotation(_ order: [Int]) {
        let valid = Set(performerIndices)
        var seen = Set<Int>()
        var next = order.filter { valid.contains($0) && seen.insert($0).inserted }
        next += performerIndices.filter { !seen.contains($0) }
        performerRotation = next.isEmpty ? [0] : next
        if !performerRotation.contains(currentPerformerIndex) {
            currentPerformerIndex = performerRotation[0]
        }
    }

    /// Performer options in user rotation order (each keeps its stable identity index).
    public var performerOptionsInRotationOrder: [WatchPerformerOption] {
        guard !partners.isEmpty else { return [] }
        let options = performerOptions
        let byIndex = Dictionary(uniqueKeysWithValues: options.map { ($0.index, $0) })
        let ordered = normalizedPerformerRotation().compactMap { byIndex[$0] }
        return ordered.isEmpty ? options : ordered
    }

    /// The next identity index in rotation after `index`, or nil for a solo roster.
    public func nextPerformerIndex(after index: Int) -> Int? {
        let rotation = normalizedPerformerRotation()
        guard rotation.count > 1, let position = rotation.firstIndex(of: index) else { return nil }
        return rotation[(position + 1) % rotation.count]
    }

    public var currentPerformerIsOwner: Bool { currentPerformer == nil }

    public func dismissSummary() {
        stage = .idle
    }

    // MARK: - Private

    private func ensureSession() {
        guard session == nil else { return }
        beginSession(title: "Strength")
    }

    private func beginSession(title: String) {
        guard session == nil else { return }
        priorSetsByExerciseAndPerformer.removeAll()
        do {
            session = try context.createSession(
                title: title,
                partnerIDs: partners.map { $0.id.uuidString }
            )
            session?.originDevice = "watch"
            var resolvedPending: [String] = []
            for name in pendingExercises {
                let resolved = resolvedExerciseName(name)
                guard !resolved.isEmpty,
                      !resolvedPending.contains(where: { $0.compare(resolved, options: .caseInsensitive) == .orderedSame }) else {
                    continue
                }
                resolvedPending.append(resolved)
            }
            session?.plannedExerciseNames = resolvedPending
            if !pendingPrescriptions.isEmpty {
                session?.setPlannedPrescriptionsPreservingExerciseNames(pendingPrescriptions)
            }
            pendingExercises = []
            pendingPrescriptions = []
            try? context.save()
        } catch {}
    }

    private func loadInitialPartners(_ names: [String],
                                     performers: [WatchSync.PerformerReference]? = nil) {
        remoteIDsByLocalPersonID.removeAll()
        defer {
            currentPerformerIndex = 0
            performerRotation = Array(0...partners.count)
        }
        if let partnerRefs = performers?.filter({ !$0.isOwner && $0.id != WatchSync.PerformerReference.ownerID }),
           !partnerRefs.isEmpty {
            var seenRemote = Set<String>()
            for ref in partnerRefs {
                let trimmed = ref.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, seenRemote.insert(ref.id).inserted else { continue }
                // Same display name, different phone identity: keep distinct lifters.
                let reusable = (try? context.allPeople())?.first { candidate in
                    !candidate.isMe
                        && candidate.name.compare(trimmed, options: .caseInsensitive) == .orderedSame
                        && !partners.contains(where: { $0.id == candidate.id })
                }
                let person = reusable ?? Person(name: trimmed, isMe: false)
                if reusable == nil {
                    context.insertPerson(person)
                    try? context.save()
                }
                partners.append(person)
                remoteIDsByLocalPersonID[person.id] = ref.id
            }
            return
        }
        var seen = Set<String>()
        for name in names {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty,
                  seen.insert(trimmed.lowercased()).inserted else { continue }
            do {
                let person = try context.findOrCreatePerson(named: trimmed)
                if !partners.contains(where: { $0.id == person.id }) {
                    partners.append(person)
                }
            } catch {}
        }
    }

    private func hydratePartners(from session: WorkoutSession) {
        partners.removeAll()
        currentPerformerIndex = 0
        let ids = session.activePartnerIDs.compactMap(UUID.init(uuidString:))
        defer {
            performerRotation = Array(0...partners.count)
        }
        guard !ids.isEmpty else { return }
        let people = (try? context.allPeople()) ?? []
        for id in ids {
            if let person = people.first(where: { $0.id == id && !$0.isMe }) {
                partners.append(person)
            }
        }
    }

    func refreshExerciseList() {
        guard let session else {
            let pending = pendingExercises.compactMap { name -> (exercise: Exercise, setCount: Int)? in
                guard let exercise = exercise(named: name) else {
                    return nil
                }
                return (exercise, 0)
            }
            exerciseList = pending
            exerciseCount = 0
            return
        }

        var seen = Set<UUID>()
        var rows: [(exercise: Exercise, setCount: Int)] = []
        for ex in session.exercisesInOrder {
            seen.insert(ex.id)
            let count = session.orderedSets.filter { $0.exercise?.id == ex.id }.count
            rows.append((ex, count))
        }

        for name in session.plannedExerciseNames {
            guard let ex = exercise(named: name),
                  !seen.contains(ex.id) else { continue }
            seen.insert(ex.id)
            rows.append((ex, 0))
        }

        exerciseList = rows
        exerciseCount = session.exercisesInOrder.count
    }

    private func updateExerciseListAfterLogging(_ exercise: Exercise) {
        if let index = exerciseList.firstIndex(where: { $0.exercise.id == exercise.id }) {
            exerciseList[index].setCount += 1
        } else {
            exerciseList.append((exercise, 1))
        }
        exerciseCount = session?.exercisesInOrder.count ?? exerciseList.count
    }

    private func recomputeTotals() {
        guard let session else {
            volume = 0
            setCount = 0
            exerciseCount = 0
            return
        }
        let working = session.orderedSets.filter { !$0.isWarmup && $0.isOwnerSet }
        setCount = working.count
        volume = working.reduce(0) {
            $0 + WorkoutMath.volume(weight: $1.effectiveLoadKg, reps: $1.reps)
        }
        exerciseCount = session.exercisesInOrder.count
    }

    private func resolvedExerciseName(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        return exercise(named: trimmed)?.name ?? trimmed
    }

    /// True when the running rest came from the plan rather than the default (R1 label).
    public private(set) var plannedRestApplied = false

    var currentPerformer: Person? {
        guard !partners.isEmpty, currentPerformerIndex > 0 else { return nil }
        let partnerIndex = currentPerformerIndex - 1
        guard partnerIndex < partners.count else { return nil }
        return partners[partnerIndex]
    }

    /// Phone identity of the lifter currently logging: `owner` or the phone
    /// `Person` UUID. Never derived from a Watch-local `Person.id`.
    public var currentPerformerRemoteID: String { activePerformer.remoteID }

    var activePerformer: WatchActivePerformer {
        guard let person = currentPerformer, !person.isMe else {
            return WatchActivePerformer(remoteID: WatchSync.PerformerReference.ownerID,
                                        displayName: "Me", localPerson: nil)
        }
        let remote = remoteIDsByLocalPersonID[person.id]
            ?? Self.legacyRemoteID(forName: person.name)
        return WatchActivePerformer(remoteID: remote, displayName: person.name, localPerson: person)
    }

    /// Deliberately nonmatching identity for name-only starts; never a phone UUID.
    static func legacyRemoteID(forName name: String) -> String {
        let normalized = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return "legacy-name:" + normalized
    }

    public var performerLabel: String? {
        guard !partners.isEmpty else { return nil }
        return currentPerformer?.name ?? "Me"
    }

    /// The lifter who owns the next set. Unlike `performerLabel`, always present
    /// for the rest screen ("Me" in a solo session).
    public var currentPerformerName: String {
        currentPerformer?.name ?? "Me"
    }

    public var performerOptions: [WatchPerformerOption] {
        guard !partners.isEmpty else { return [] }
        return [WatchPerformerOption(index: 0, name: "Me", isMe: true)]
            + partners.enumerated().map { offset, partner in
                WatchPerformerOption(index: offset + 1, name: partner.name, isMe: false)
            }
    }

    private func normalizedPerformerRotation() -> [Int] {
        let valid = Array(0...partners.count)
        var seen = Set<Int>()
        var ordered = performerRotation.filter { valid.contains($0) && seen.insert($0).inserted }
        ordered += valid.filter { !seen.contains($0) }
        return ordered
    }

    public var resolvedEffortRPE: Double? {
        effortMode.rpeValue(from: effortValue)
    }

    private func advancePerformer() {
        let order = normalizedPerformerRotation()
        guard order.count > 1 else {
            if let only = order.first { currentPerformerIndex = only }
            return
        }
        let position = order.firstIndex(of: currentPerformerIndex) ?? (order.count - 1)
        currentPerformerIndex = order[(position + 1) % order.count]
    }

    public var previousSetHint: String? {
        guard case .keypad(let exercise) = stage else { return nil }
        let working = priorSets(for: exercise).filter {
            !$0.isWarmup && belongsToCurrentPerformer($0)
        }
        guard let last = working.last else { return nil }
        return {
            #if os(Linux)
            "Previous: \(Format.previousShort(last.effectiveLoadKg, reps: last.reps, unit: unit))"
            #else
            String(localized: "Previous: \(Format.previousShort(last.effectiveLoadKg, reps: last.reps, unit: unit))", bundle: FeatureLocalization.bundle)
            #endif
        }()
    }

    public var previousWorkoutHistoryLines: [WatchSetHistoryLine] {
        guard case .keypad(let exercise) = stage else { return [] }
        return historyLines(from: priorSets(for: exercise).filter(belongsToCurrentPerformer))
    }

    public var currentWorkoutHistoryLines: [WatchSetHistoryLine] {
        guard case .keypad(let exercise) = stage, let session else { return [] }
        let sets = session.orderedSets.filter {
            $0.exercise?.id == exercise.id && belongsToCurrentPerformer($0)
        }
        return historyLines(from: sets)
    }

    public var currentWorkingSetIndex: Int {
        guard case .keypad = stage else { return 1 }
        let completed = currentWorkoutHistoryLines.filter { !$0.isWarmup }.count
        return completed + 1
    }

    public func weightValue(_ kg: Double) -> String {
        Format.weightValue(kg, unit: unit, decimals: 0)
    }

    /// The working weight expressed in the user's display unit (lb/kg). The watch
    /// keypad binds this so the digital crown can select decimal display-unit
    /// values while plate shortcuts make larger changes; canonical-kg storage stays in
    /// `currentWeight`. Reading/writing here converts, so the two never drift.
    public var currentWeightDisplay: Double {
        get { WorkoutMath.display(currentWeight, in: unit) }
        set { currentWeight = WorkoutMath.canonical(newValue, from: unit) }
    }

    /// The current weight formatted for the keypad to one practical crown
    /// detent (e.g. "47.5") while trimming a trailing ".0".
    public var currentWeightText: String {
        Format.weightValue(currentWeight, unit: unit, decimals: 1)
    }

    /// Session length in seconds (0 without a session).
    public var durationSeconds: TimeInterval {
        guard let session else { return 0 }
        return max(0, (session.endedAt ?? Date()).timeIntervalSince(session.date))
    }

    public var durationText: String {
        guard session != nil else { return "0:00" }
        let total = Int(durationSeconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func historyLines(from sets: [SetEntry]) -> [WatchSetHistoryLine] {
        var workingIndex = 0
        return sets.sorted { $0.order < $1.order }.enumerated().map { offset, set in
            if set.isWarmup {
                return WatchSetHistoryLine(
                    id: offset,
                    setID: set.id,
                    label: "W",
                    weightText: Format.weightValue(set.effectiveLoadKg, unit: unit, decimals: 1),
                    reps: set.reps,
                    rpe: set.rpe,
                    isWarmup: true
                )
            }
            workingIndex += 1
            return WatchSetHistoryLine(
                id: offset,
                setID: set.id,
                label: "\(workingIndex)",
                weightText: Format.weightValue(set.effectiveLoadKg, unit: unit, decimals: 1),
                reps: set.reps,
                rpe: set.rpe,
                isWarmup: false
            )
        }
    }

    func belongsToCurrentPerformer(_ set: SetEntry) -> Bool {
        if let performer = currentPerformer {
            return set.performedBy?.id == performer.id
        }
        return set.isOwnerSet
    }

    private func completeSession(cooldown seconds: TimeInterval) {
        WatchLocalHistoryMutation.notify()
        session?.endedAt = Date()
        session?.cooldownSeconds = seconds
        try? context.save()
    }

    private func syncLogSet(session: WorkoutSession, exercise: Exercise, set: SetEntry) {
        WatchLocalHistoryMutation.notify()
        var dict: [String: Any] = [
            "action": "log_set",
            "session_id": session.id.uuidString,
            "set_id": set.id.uuidString,
            "exercise": exercise.name,
            // The phone stores this as the user-entered weight and applies the
            // exercise's accounting once. Sending effectiveLoadKg here made
            // barbell bar weight (and legacy paired-bell multipliers) count twice.
            "weight": set.weight,
            "reps": set.reps,
            "is_warmup": set.isWarmup,
            "timestamp": Date().timeIntervalSince1970,
            "session_title": session.title,
            "planned_exercises": session.plannedExerciseNames,
            "planned_rep_ladder": session.plannedRepLadder,
        ]
        if let planPayload {
            let payload = planPayload.propertyList
            if !payload.isEmpty { dict[WatchPlanPayload.transportKey] = payload }
        }
        if let rpe = set.rpe {
            dict["rpe"] = rpe
            dict["effort_mode"] = effortMode.rawValue
            dict["effort_value"] = effortValue
        }
        if let planKey = session.planKey {
            dict["plan_key"] = planKey
        }
        if let provenance = WatchScheduledOccurrenceProvenance(workoutSession: session) {
            dict.merge(provenance.userInfoFields) { _, new in new }
        }
        if let performer = currentPerformer {
            dict["performed_by"] = performer.name
            dict["performed_by_id"] = performer.id.uuidString
        }
        lastSyncPayload = dict
        lastPerformedByName = currentPerformer?.name
    }

    /// Heart-rate samples (seconds since workout start) the Watch collected during
    /// the session; refreshed by the views before each end-of-session send.
    public private(set) var recordedHeartRate: [HRSamplePoint] = []

    public func recordHeartRate(_ samples: [HRSamplePoint]) {
        // Keep the richest capture: the live manager is reset when the workout stops.
        guard samples.count >= recordedHeartRate.count else { return }
        recordedHeartRate = samples
        // The completion transport and history must read the same durable series.
        // Previously only the phone received HR; the Watch session stayed empty.
        if let session, !samples.isEmpty, samples.count >= session.hrSamplePoints.count {
            session.hrSamplePoints = samples
            try? context.save()
        }
    }

    /// Durable completion-transfer identity, minted once per Watch session.
    public private(set) var completionRoute: WatchStrengthCompletionRoute?
    /// True when the last chunked enqueue failed and the payload carries no HR.
    public private(set) var completionHeartRateOmitted = false

    /// Journals the finalized HR as chunks and builds a small `end_session`. The caller
    /// sends the payload, then `outbox.flush()`. Falls back to the legacy payload (no HR
    /// chunks) when there is no HR or the journal could not be persisted.
    @MainActor
    public func endSessionPayload(completionOutbox: WatchStrengthCompletionOutbox) -> [String: Any]? {
        guard let session else { return nil }
        guard !recordedHeartRate.isEmpty else { return endSessionPayload() }
        let route = completionRoute ?? WatchStrengthCompletionRoute(sessionID: session.id, transferID: UUID(), captureEpoch: UUID())
        completionRoute = route
        guard let final = completionOutbox.enqueue(samples: recordedHeartRate, startedAt: session.date, route: route),
              final > 0 else {
            // Never fall back to the unbudgeted flat payload; the series stays in memory for Retry.
            completionHeartRateOmitted = true
            return endSessionPayload()
        }
        completionHeartRateOmitted = false
        return endSessionPayload(finalSequence: final)
    }

    /// `finalSequence` must come only from the durable HR outbox (`WatchHeartRateOutbox.finalSequence`);
    /// legacy Watch-only payloads pass nil and carry no sequence.
    public func endSessionPayload(finalSequence: Int? = nil) -> [String: Any]? {
        guard let session else { return nil }
        var payload: [String: Any] = [
            "action": "end_session",
            "session_id": session.id.uuidString,
            "ended_at": (session.endedAt ?? Date()).timeIntervalSince1970,
            "cooldown_seconds": Int(session.cooldownSeconds),
            "session_title": session.title,
            "planned_exercises": session.plannedExerciseNames,
            "planned_rep_ladder": session.plannedRepLadder,
            "exercises": session.exercisesInOrder.map { $0.name },
        ]
        // Versioned, additive completion metadata. Minted once and reused by retries.
        let completionID = session.completionID.flatMap(UUID.init(uuidString:)) ?? UUID()
        session.completionID = completionID.uuidString
        let endedAt = session.endedAt ?? Date()
        let reason = StrengthEndReason(rawValue: session.endReasonRaw ?? "") ?? .user
        payload[StrengthCompletionKey.reason] = reason.rawValue
        payload[StrengthCompletionKey.completionID] = completionID.uuidString
        payload[StrengthCompletionKey.version] = 2
        if reason == .inactivity {
            payload[StrengthCompletionKey.inactivityDeadline] = endedAt.timeIntervalSince1970
        }
        if let planPayload {
            let planData = planPayload.propertyList
            if !planData.isEmpty { payload[WatchPlanPayload.transportKey] = planData }
        }
        if let planKey = session.planKey {
            payload["plan_key"] = planKey
        }
        if let provenance = WatchScheduledOccurrenceProvenance(workoutSession: session) {
            payload.merge(provenance.userInfoFields) { _, new in new }
        }
        if let route = completionRoute, let finalSequence, !recordedHeartRate.isEmpty {
            // Chunked, receipt-backed delivery: only the route and watermark travel here.
            payload[WatchStrengthCompletionKey.transferID] = route.transferID.uuidString
            payload[WatchStrengthCompletionKey.captureEpoch] = route.captureEpoch.uuidString
            payload[WatchStrengthCompletionKey.finalSequence] = finalSequence
            payload["hr_sample_count"] = recordedHeartRate.count
            payload["hr_source"] = HeartRateSource.watchHealthKit.rawValue
            payload["hr_captured_at"] = Date().timeIntervalSince1970
        } else if !recordedHeartRate.isEmpty && !completionHeartRateOmitted {
            payload[WatchStrengthHeartRate.transportKey] = WatchStrengthHeartRate.encode(recordedHeartRate)
            payload["hr_sample_count"] = recordedHeartRate.count
            // Legacy end_session has no durable outbox cursor. Never invent one.
            if let finalSequence { payload["hr_final_sequence"] = finalSequence }
            payload["hr_source"] = HeartRateSource.watchHealthKit.rawValue
            payload["hr_captured_at"] = Date().timeIntervalSince1970
        }
        return payload
    }
}
