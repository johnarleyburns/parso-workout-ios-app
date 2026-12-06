#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

@MainActor
struct WorkoutRepSchemeTests {
    private func makeContext() throws -> ModelContext {
        ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
    }

    private func exercise(_ name: String, in context: ModelContext) throws -> Exercise {
        try WorkoutRepository.findOrCreateExercise(named: name, in: context)
    }

    @Test func usedPrefersTheChosenLadderThenExplicitPlanThenLoggedSets() throws {
        let context = try makeContext()
        let session = WorkoutSession(title: "Test", date: Date())
        context.insert(session)

        #expect(WorkoutRepScheme.used(by: session) == nil)

        session.plannedExerciseNames = ["Bench Press"]
        session.plannedPrescriptions = [
            PlannedExercisePrescription(
                exerciseName: "Bench Press",
                sets: [PlannedSetPrescription(targetReps: 12),
                       PlannedSetPrescription(targetReps: 10),
                       PlannedSetPrescription(targetReps: 8)])
        ]
        #expect(WorkoutRepScheme.used(by: session) == [12, 10, 8])

        session.plannedRepLadder = [5, 5, 5]
        #expect(WorkoutRepScheme.used(by: session) == [5, 5, 5])
    }

    @Test func lastUsedComesFromTheNewestWorkoutAndIgnoresDeletedSessions() throws {
        let context = try makeContext()
        let old = WorkoutSession(title: "Old", date: Date(timeIntervalSince1970: 100))
        old.plannedRepLadder = [12, 10, 8]
        let newest = WorkoutSession(title: "New", date: Date(timeIntervalSince1970: 300))
        newest.plannedRepLadder = [10, 10, 10]
        let deleted = WorkoutSession(title: "Deleted", date: Date(timeIntervalSince1970: 400))
        deleted.deletedAt = Date()
        deleted.plannedRepLadder = [1, 1, 1]
        context.insert(old)
        context.insert(newest)
        context.insert(deleted)

        #expect(WorkoutRepScheme.lastUsed(in: [old, newest, deleted]) == [10, 10, 10])
        #expect(WorkoutRepScheme.lastUsed(in: [old, newest], excluding: newest.id) == [12, 10, 8])
    }

    @Test func changingTheSchemeFreezesStartedExercisesAndUpdatesUnstartedOnes() throws {
        let context = try makeContext()
        let bench = try exercise("Bench Press", in: context)
        let squat = try exercise("Back Squat", in: context)
        let session = WorkoutSession(title: "Test", date: Date())
        session.plannedExerciseNames = ["Bench Press", "Back Squat"]
        session.plannedRepLadder = [8, 8, 8]
        context.insert(session)
        _ = try WorkoutRepository.addSet(to: session, exercise: bench, weightKg: 60,
                                         reps: 8, in: context)

        #expect(WorkoutRepScheme.apply([5, 5, 5], to: session))

        #expect(session.plannedRepLadder == [5, 5, 5])
        let benchPlan = try #require(session.explicitPlannedSets(
            forPerformerID: nil, exerciseName: "Bench Press"))
        #expect(benchPlan.map(\.targetReps) == [8, 8, 8])
        // The untouched movement follows the new workout-wide ladder.
        let squatPlan = try #require(session.explicitPlannedSets(
            forPerformerID: nil, exerciseName: "Back Squat"))
        #expect(squatPlan.map(\.targetReps) == [5, 5, 5])
        _ = squat
    }

    @Test func changingTheSchemeRewritesUnstartedPresetRowsButKeepsTheirLoads() throws {
        let context = try makeContext()
        let session = WorkoutSession(title: "Test", date: Date())
        session.plannedExerciseNames = ["Back Squat"]
        session.plannedRepLadder = [10, 10, 10]
        session.plannedPrescriptions = [
            PlannedExercisePrescription(
                exerciseName: "Back Squat",
                sets: [PlannedSetPrescription(targetReps: 10, targetWeightKg: 100),
                       PlannedSetPrescription(targetReps: 10, targetWeightKg: 105),
                       PlannedSetPrescription(targetReps: 10, targetWeightKg: 110)])
        ]
        context.insert(session)

        #expect(WorkoutRepScheme.apply([5, 5, 5], to: session))

        let plan = try #require(session.explicitPlannedSets(
            forPerformerID: nil, exerciseName: "Back Squat"))
        #expect(plan.map(\.targetReps) == [5, 5, 5])
        #expect(plan.map(\.targetWeightKg) == [100.0, 105.0, 110.0])
    }

    @Test func seedUsesLastHistoryThenFallsBackToEightByEightByEight() throws {
        let context = try makeContext()
        let past = WorkoutSession(title: "Past", date: Date(timeIntervalSince1970: 100))
        past.plannedRepLadder = [12, 10, 8]
        context.insert(past)

        let session = WorkoutSession(title: "New", date: Date())
        context.insert(session)
        WorkoutRepScheme.seedIfNeeded(session, from: [past])
        #expect(session.plannedRepLadder == [12, 10, 8])

        let empty = WorkoutSession(title: "Empty", date: Date())
        context.insert(empty)
        WorkoutRepScheme.seedIfNeeded(empty, from: [])
        #expect(empty.plannedRepLadder == WorkoutRepScheme.fallback)
    }
}
#endif
