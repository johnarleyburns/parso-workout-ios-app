import Foundation
import SwiftData
import CadenceCore

/// Home keeps a snapshot of history records in `@State` instead of owning
/// all-history `@Query` arrays. A SwiftData save on the main context (for
/// example the active strength HR flush) re-evaluated every query and rebuilt
/// the whole Today tree even though no history changed; reloading explicitly
/// only on real history/schedule/readiness changes removes that invalidation
/// path while keeping the existing value/route helpers intact.
extension HomeView {
    @MainActor
    func reloadHomeHistoryRecords() {
        let loadedSessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]))) ?? []
        sessions = loadedSessions
        resumableSessions = loadedSessions.filter { $0.endedAt == nil && $0.deletedAt == nil }
        cardio = (try? context.fetch(FetchDescriptor<CardioWorkout>(
            sortBy: [SortDescriptor(\CardioWorkout.start, order: .reverse)]))) ?? []
        mindfulnessSessions = (try? context.fetch(FetchDescriptor<MindfulnessSession>(
            sortBy: [SortDescriptor(\MindfulnessSession.start, order: .reverse)]))) ?? []
        assessments = (try? context.fetch(FetchDescriptor<Assessment>(
            sortBy: [SortDescriptor(\Assessment.date, order: .reverse)]))) ?? []
        readinessEntries = (try? context.fetch(FetchDescriptor<ReadinessEntry>(
            sortBy: [SortDescriptor(\ReadinessEntry.date, order: .reverse)]))) ?? []
        reloadHomeScheduledWorkouts()
        favoriteExercises = (try? context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { $0.isFavorite },
            sortBy: [SortDescriptor(\Exercise.name)]))) ?? []
    }

    /// Schedule edits do not change workout history; keep the reload bounded
    /// to the small scheduled-workout set instead of re-fetching every session.
    @MainActor
    func reloadHomeScheduledWorkouts() {
        scheduledWorkouts = (try? context.fetch(FetchDescriptor<ScheduledWorkout>(
            sortBy: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                     SortDescriptor(\ScheduledWorkout.title)]))) ?? []
    }
}
