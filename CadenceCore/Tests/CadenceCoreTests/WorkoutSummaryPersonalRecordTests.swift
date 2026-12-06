#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
@testable import CadenceCore

/// Field test 2026-12-06: a completed workout must carry the PR moments the
/// summary and Coach says celebrate, including the exercise each one belongs to.
@MainActor
struct WorkoutSummaryPersonalRecordTests {

    private func makeContext() throws -> ModelContext {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        return ModelContext(container)
    }

    @Test func summaryCarriesPersonalRecordsWithExerciseNames() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", in: ctx)

        let prior = try WorkoutRepository.createSession(
            title: "Prior", date: Date(timeIntervalSince1970: 1_000), in: ctx)
        _ = try WorkoutRepository.addSet(to: prior, exercise: bench, weightKg: 100, reps: 5, in: ctx)
        prior.endedAt = prior.date.addingTimeInterval(600)

        let current = try WorkoutRepository.createSession(
            title: "Push", date: Date(timeIntervalSince1970: 2_000), in: ctx)
        _ = try WorkoutRepository.addSet(to: current, exercise: bench, weightKg: 105, reps: 5, in: ctx)
        _ = try WorkoutRepository.addSet(to: current, exercise: bench, weightKg: 110, reps: 3, in: ctx)
        current.endedAt = current.date.addingTimeInterval(900)

        let summary = WorkoutSummaryData.from(session: current,
                                              rule: .topWeight,
                                              formula: .epley)
        let record = try #require(summary.personalRecords.first)
        #expect(record.exerciseName == "Bench Press")
        #expect(abs(record.weightKg - 110) <= 0.001)
        #expect(record.reps == 3)
    }

    @Test func summaryWithoutABetterSetHasNoPersonalRecords() throws {
        let ctx = try makeContext()
        let squat = try WorkoutRepository.findOrCreateExercise(named: "Back Squat", in: ctx)

        let prior = try WorkoutRepository.createSession(
            title: "Prior", date: Date(timeIntervalSince1970: 3_000), in: ctx)
        _ = try WorkoutRepository.addSet(to: prior, exercise: squat, weightKg: 140, reps: 5, in: ctx)
        prior.endedAt = prior.date.addingTimeInterval(600)

        let current = try WorkoutRepository.createSession(
            title: "Legs", date: Date(timeIntervalSince1970: 4_000), in: ctx)
        _ = try WorkoutRepository.addSet(to: current, exercise: squat, weightKg: 135, reps: 5, in: ctx)
        current.endedAt = current.date.addingTimeInterval(900)

        let summary = WorkoutSummaryData.from(session: current,
                                              rule: .topWeight,
                                              formula: .epley)
        #expect(summary.personalRecords.isEmpty)
    }
}
#endif
