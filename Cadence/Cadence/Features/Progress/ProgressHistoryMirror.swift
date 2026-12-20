import Foundation
import SwiftData
import CadenceCore

/// Explicit snapshot of Progress history. The analytics owner previously held
/// five all-history `@Query` arrays; any live-workout SwiftData save (the HR
/// flush) re-evaluated the whole Progress screen even though no set/history
/// changed. Reloading only on real history/assessment/readiness notifications
/// keeps scrolling smooth and lets the prepared background projection own the
/// heavy work.
extension ProgressAnalyticsView {
    @MainActor
    func reloadProgressRecords() {
        let loadedSessions = (try? modelContext.fetch(FetchDescriptor<WorkoutSession>(
            sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]))) ?? []
        sessions = loadedSessions
        cardio = (try? modelContext.fetch(FetchDescriptor<CardioWorkout>(
            sortBy: [SortDescriptor(\CardioWorkout.start, order: .reverse)]))) ?? []
        mindfulnessSessions = (try? modelContext.fetch(FetchDescriptor<MindfulnessSession>(
            sortBy: [SortDescriptor(\MindfulnessSession.start, order: .reverse)]))) ?? []
        allAssessments = (try? modelContext.fetch(FetchDescriptor<Assessment>(
            sortBy: [SortDescriptor(\Assessment.date, order: .forward)]))) ?? []
        readinessEntries = (try? modelContext.fetch(FetchDescriptor<ReadinessEntry>(
            sortBy: [SortDescriptor(\ReadinessEntry.date, order: .reverse)]))) ?? []
        let nextSignature = loadedSessions.map {
            ProgressSessionSignature(id: $0.id, date: $0.date,
                                     updatedAt: $0.updatedAt,
                                     deletedAt: $0.deletedAt)
        }
        if progressSignature != Optional(nextSignature) { progressSignature = nextSignature }
    }
}
