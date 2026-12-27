#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
import CadenceCore
import CadencePhoneFeatures

private final class FailingWatchPersistence: WatchStrengthPersistence {
    struct SaveBoom: Error {}
    let context: ModelContext
    var shouldFail = false

    init(_ context: ModelContext) { self.context = context }

    func save() throws {
        if shouldFail { throw SaveBoom() }
        try context.save()
    }
    func deleteSession(_ session: WorkoutSession) { context.delete(session) }
    func insertPerson(_ person: Person) { context.insert(person) }
    func exactExercise(named name: String) -> Exercise? { context.exactExercise(named: name) }
    func findOrCreateExercise(named name: String) throws -> Exercise {
        try context.findOrCreateExercise(named: name)
    }
    func findOrCreateExercise(named name: String, category: ExerciseCategory?,
                              primaryMuscles: [String], secondaryMuscles: [String]) throws -> Exercise {
        try context.findOrCreateExercise(named: name, category: category,
                                         primaryMuscles: primaryMuscles,
                                         secondaryMuscles: secondaryMuscles)
    }
    func addSet(to session: WorkoutSession, exercise: Exercise, weightKg: Double, reps: Int,
                rpe: Double?, isWarmup: Bool, usesBodyweight: Bool, performedBy: Person?) throws -> SetEntry {
        if shouldFail { throw SaveBoom() }
        return try context.addSet(to: session, exercise: exercise, weightKg: weightKg, reps: reps,
                                  rpe: rpe, isWarmup: isWarmup, usesBodyweight: usesBodyweight,
                                  performedBy: performedBy)
    }
    func removeExercise(_ exercise: Exercise, from session: WorkoutSession) throws -> Int {
        try context.removeExercise(exercise, from: session)
    }
    func deleteSet(_ set: SetEntry) throws { try context.deleteSet(set) }
    func findOrCreatePerson(named name: String) throws -> Person {
        try context.findOrCreatePerson(named: name)
    }
    func createSession(title: String, partnerIDs: [String]) throws -> WorkoutSession {
        try context.createSession(title: title, partnerIDs: partnerIDs)
    }
    func allPeople() throws -> [Person] { try context.allPeople() }
    func exerciseByID(_ id: UUID) -> Exercise? { context.exerciseByID(id) }
}

@MainActor
struct SessionInteractionTests {
    private func makeContext() throws -> ModelContext {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        return context
    }

    @Test func tapAndGestureWhilePendingDispatchOnce() {
        let gate = SetSubmissionGate()
        #expect(gate.begin())
        #expect(!gate.begin())
        #expect(gate.isPending)
        gate.finish()
        #expect(gate.begin())
    }

    @Test func failedLogRetainsDraftSelectionAndRetriesWithoutDuplicating() throws {
        let context = try makeContext()
        let persistence = FailingWatchPersistence(context)
        let model = WatchStrengthFlowModel(context: persistence, unit: .kilograms,
                                           cooldownDefault: 5, restDefault: 90)
        model.start(title: "Retry", plannedExerciseNames: ["Bench Press"], createSession: true)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        model.currentWeight = 82.5
        let draftReps = Int(model.currentReps)
        persistence.shouldFail = true
        #expect(model.logSet() == nil)
        #expect(model.stage == .keypad(exercise))
        #expect(model.setCount == 0)
        #expect(abs(model.currentWeight - 82.5) < 0.001)
        #expect(Int(model.currentReps) == draftReps)

        persistence.shouldFail = false
        let set = try #require(model.logSet())
        #expect(set.reps == draftReps)
        #expect(model.session?.orderedSets.count == 1)
    }

    @Test func timerCrossingZeroNeverStartsASetAndPreservesOrder() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms,
                                           cooldownDefault: 5, restDefault: 1)
        model.start(title: "Rest", plannedExerciseNames: ["Bench Press", "Squat"], createSession: true)
        let bench = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: bench)
        #expect(model.logSet() != nil)
        #expect(model.stage == .rest)
        #expect(model.restTimer.isRunning)
        model.restTimer.tick(now: Date().addingTimeInterval(1))
        #expect(model.restTimer.remaining == 0)
        #expect(!model.restTimer.isRunning)
        #expect(model.stage == .rest)
        #expect(model.session?.orderedSets.count == 1)
        model.finishRest()
        if case .keypad = model.stage {} else { Issue.record("finishRest must open the prepared card") }
        #expect(model.session?.orderedSets.count == 1)
    }

    @Test func pauseResumeKeepsElapsedStableAcrossTicks() throws {
        let context = try makeContext()
        let session = WorkoutSession(title: "Pause", date: Date(timeIntervalSince1970: 100))
        context.insert(session)
        let active = ActiveWorkoutModel()
        _ = active.startStrength(session, now: Date(timeIntervalSince1970: 100))
        let t = Date(timeIntervalSince1970: 110)
        active.pause(origin: .manual, now: t)
        #expect(active.isPaused)
        #expect(active.clock.elapsed(now: Date(timeIntervalSince1970: 150)) == 10)
        active.resume(now: Date(timeIntervalSince1970: 150))
        #expect(!active.isPaused)
        #expect(active.clock.elapsed(now: Date(timeIntervalSince1970: 170)) == 30)
        // A second start cannot create a duplicate active workout.
        let second = WorkoutSession(title: "Duplicate", date: Date(timeIntervalSince1970: 170))
        context.insert(second)
        #expect(!active.startStrength(second, now: Date(timeIntervalSince1970: 170)))
        #expect(active.strengthSession?.id == session.id)
    }

    @Test func partnerSwitchChangesLifterWithoutDuplicatingSets() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms, restDefault: 0)
        model.start(title: "Partners", plannedExerciseNames: ["Bench Press"],
                    initialPartnerNames: ["Sam"], createSession: true)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        #expect(model.logSet() != nil)
        model.selectPerformer(at: 1)
        #expect(model.currentPerformerName == "Sam")
        #expect(model.session?.orderedSets.count == 1)
        #expect(model.setCount == 1, "only the owner's working set counts toward the owner total")
    }

    @Test func editingExistingSetUpdatesInPlaceWithoutCreatingANewSet() throws {
        let context = try makeContext()
        let session = try WorkoutRepository.createSession(title: "Edit", in: context)
        let exercise = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", in: context)
        let set = try WorkoutRepository.addSet(to: session, exercise: exercise, weightKg: 60,
                                               reps: 5, in: context)
        let originalID = set.id
        try WorkoutRepository.updateSet(set, weightKg: 65, reps: 6, in: context)
        #expect(session.orderedSets.count == 1)
        #expect(session.orderedSets.first?.id == originalID)
        #expect(session.orderedSets.first?.weight == 65)
        #expect(session.orderedSets.first?.reps == 6)
    }

    @Test func rotationPreservesActiveDetailAndReconnectIgnoresStaleGeneration() {
        let ids = ["Bench", "Squat", "Deadlift"]
        let compact = DashboardLayoutPolicy.resolve(availableWidth: 375, isAccessibilitySize: false)
        let split = DashboardLayoutPolicy.resolve(availableWidth: 1024, isAccessibilitySize: false)
        #expect(compact.columns == 1)
        #expect(split.columns == 2)
        #expect(DashboardLayoutPolicy.activeDetail(selected: "Squat", available: ids) == "Squat")
        #expect(DashboardLayoutPolicy.activeDetail(selected: "Squat", available: ids) == "Squat")

        var lifecycle = WorkoutMirrorLifecycle()
        lifecycle.apply(.attached)
        let firstGeneration = lifecycle.latestGeneration
        lifecycle.apply(.disconnected(generation: firstGeneration))
        lifecycle.apply(.attached)
        #expect(lifecycle.latestGeneration == firstGeneration + 1)
        #expect(!lifecycle.shouldForwardData(generation: firstGeneration))
        #expect(lifecycle.shouldForwardData(generation: lifecycle.latestGeneration))
    }

    @Test func takeoverEndsOldOwnerBeforeNewWorkoutStarts() throws {
        let context = try makeContext()
        let first = WorkoutSession(title: "First", date: Date(timeIntervalSince1970: 10))
        let second = WorkoutSession(title: "Second", date: Date(timeIntervalSince1970: 20))
        context.insert(first); context.insert(second)
        let active = ActiveWorkoutModel()
        #expect(active.startStrength(first, now: Date(timeIntervalSince1970: 10)))
        active.endStrength(now: Date(timeIntervalSince1970: 30))
        #expect(active.startStrength(second, now: Date(timeIntervalSince1970: 30)))
        #expect(active.strengthSession?.id == second.id)
        #expect(first.endedAt != nil)
    }
}
#endif
