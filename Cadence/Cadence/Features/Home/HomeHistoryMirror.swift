import Foundation
import SwiftData
import CadenceCore

/// Value-only history summary published off the main actor. Home's Today
/// surface and its cache keys never need the full all-history model graph on
/// the main context; that launch walk froze the first frame for several
/// seconds on large logs.
struct HomeHistorySnapshot: Equatable, Sendable {
    var sessionCount: Int = 0
    var cardioCount: Int = 0
    var mindfulnessCount: Int = 0
    var sessionsStamp: String = ""
    var cardioStamp: String = ""
    var hasEligibleCompletedHistory: Bool = false

    static let empty = HomeHistorySnapshot()
}

/// Home keeps small snapshots in `@State` instead of owning all-history
/// `@Query` arrays. The resumable session is the only bounded model read on the
/// main actor; history counts, cache stamps and eligibility are computed on a
/// background ModelContext and published as values.
extension HomeView {
    @MainActor
    func reloadHomeHistoryRecords() {
        let resumableDescriptor = FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.endedAt == nil && $0.deletedAt == nil },
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)])
        resumableSessions = (try? context.fetch(resumableDescriptor)) ?? []
        assessments = (try? context.fetch(FetchDescriptor<Assessment>(
            sortBy: [SortDescriptor(\Assessment.date, order: .reverse)]))) ?? []
        let readinessCutoff = Calendar.current.date(byAdding: .day, value: -45, to: Date())
            ?? Date().addingTimeInterval(-45 * 86_400)
        readinessEntries = (try? context.fetch(FetchDescriptor<ReadinessEntry>(
            predicate: #Predicate { $0.date >= readinessCutoff },
            sortBy: [SortDescriptor(\ReadinessEntry.date, order: .reverse)]))) ?? []
        reloadHomeScheduledWorkouts()
        favoriteExercises = (try? context.fetch(FetchDescriptor<Exercise>(
            predicate: #Predicate<Exercise> { $0.isFavorite },
            sortBy: [SortDescriptor(\Exercise.name)]))) ?? []

        let container = context.container
        let generation = UUID()
        homeHistorySnapshotGeneration = generation
        Task { [container, generation] in
            let snapshot = await Task.detached(priority: .utility) { () -> HomeHistorySnapshot in
                let bg = ModelContext(container)
                let allSessions = (try? bg.fetch(FetchDescriptor<WorkoutSession>(
                    sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]))) ?? []
                let allCardio = (try? bg.fetch(FetchDescriptor<CardioWorkout>(
                    sortBy: [SortDescriptor(\CardioWorkout.start, order: .reverse)]))) ?? []
                let allMindfulness = (try? bg.fetch(FetchDescriptor<MindfulnessSession>(
                    sortBy: [SortDescriptor(\MindfulnessSession.start, order: .reverse)]))) ?? []
                let now = Date()
                var snapshot = HomeHistorySnapshot()
                snapshot.sessionCount = allSessions.count
                snapshot.cardioCount = allCardio.count
                snapshot.mindfulnessCount = allMindfulness.count
                snapshot.sessionsStamp = HomeHistoryStamp.make(
                    count: allSessions.count,
                    latestChange: allSessions.compactMap(\.updatedAt).max(),
                    ids: allSessions.map(\.id))
                snapshot.cardioStamp = HomeHistoryStamp.make(
                    count: allCardio.count,
                    latestChange: allCardio.compactMap(\.updatedAt).max(),
                    ids: allCardio.map(\.id))
                snapshot.hasEligibleCompletedHistory =
                    allSessions.contains {
                        $0.deletedAt == nil && $0.countsAsStrengthHistory && $0.date <= now
                    } || allCardio.contains {
                        $0.deletedAt == nil && $0.end != nil && $0.start <= now
                    } || allMindfulness.contains {
                        $0.kind == .yoga && $0.endedAt != nil && $0.start <= now
                    }
                return snapshot
            }.value
            guard !Task.isCancelled, homeHistorySnapshotGeneration == generation else { return }
            if homeHistorySnapshot != snapshot { homeHistorySnapshot = snapshot }
        }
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
