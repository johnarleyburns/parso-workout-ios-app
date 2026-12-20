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
            sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        sessions = loadedSessions
        resumableSessions = loadedSessions.filter { $0.endedAt == nil && $0.deletedAt == nil }
        cardio = (try? context.fetch(FetchDescriptor<CardioWorkout>(
            sortBy: [SortDescriptor(\.start, order: .reverse)]))) ?? []
        mindfulnessSessions = (try? context.fetch(FetchDescriptor<MindfulnessSession>(
            sortBy: [SortDescriptor(\.start, order: .reverse)]))) ?? []
        assessments = (try? context.fetch(FetchDescriptor<Assessment>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        readinessEntries = (try? context.fetch(FetchDescriptor<ReadinessEntry>(
            sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        scheduledWorkouts = (try? context.fetch(FetchDescriptor<ScheduledWorkout>(
            sortBy: [SortDescriptor(\.scheduledDate), SortDescriptor(\.title)]))) ?? []
        favoriteExercises = (try? context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { $0.isFavorite },
            sortBy: [SortDescriptor(\.name)]))) ?? []
    }
}
