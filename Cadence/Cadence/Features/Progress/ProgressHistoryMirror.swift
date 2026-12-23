import Foundation
import SwiftData
import CadenceCore

/// Value-only snapshot of Progress history. Fetched and aggregated on a
/// background `ModelContext` so the Progress root and its scrolling list never
/// walk SwiftData models on the main actor. Every field is `Sendable`.
struct ProgressHistorySnapshot: Equatable, Sendable {
    var signature: [ProgressSessionSignature] = []
    /// Non-deleted session dates used by the consistency heatmap.
    var consistencyDates: [Date] = []
    var assessmentSummaries: [AssessmentSummary] = []
    var sessionCount: Int = 0
    var latestSessionTitle: String?
    var latestSessionDate: Date?
    var recentSessionCount: Int = 0

    static let empty = ProgressHistorySnapshot()
}

/// Explicit snapshot of Progress history. The analytics owner previously held
/// five all-history `@Query` arrays; any live-workout SwiftData save (the HR
/// flush) re-evaluated the whole Progress screen even though no set/history
/// changed. Reloading only on real history/assessment/readiness notifications
/// keeps scrolling smooth and lets the prepared background projection own the
/// heavy work.
extension ProgressAnalyticsView {
    @MainActor
    func reloadProgressRecords() {
        reloadTodayReadiness()
        let container = modelContext.container
        let generation = UUID()
        progressHistoryGeneration = generation
        Task { @MainActor in
            let snapshot = await Task.detached(priority: .utility) { () -> ProgressHistorySnapshot in
                let background = ModelContext(container)
                let sessions = (try? background.fetch(FetchDescriptor<WorkoutSession>(
                    sortBy: [SortDescriptor(\WorkoutSession.date, order: .reverse)]))) ?? []
                let assessments = (try? background.fetch(FetchDescriptor<Assessment>(
                    sortBy: [SortDescriptor(\Assessment.date, order: .forward)]))) ?? []
                let now = Date()
                let recentCutoff = Calendar.current.date(byAdding: .day, value: -28, to: now) ?? now
                let active = sessions.filter { $0.deletedAt == nil }
                return ProgressHistorySnapshot(
                    signature: sessions.map {
                        ProgressSessionSignature(id: $0.id, date: $0.date,
                                                 updatedAt: $0.updatedAt,
                                                 deletedAt: $0.deletedAt)
                    },
                    consistencyDates: active.map(\.date),
                    assessmentSummaries: AssessmentMath.summaries(from: assessments),
                    sessionCount: active.count,
                    latestSessionTitle: active.first?.title,
                    latestSessionDate: active.first?.date,
                    recentSessionCount: active.filter { $0.date >= recentCutoff }.count)
            }.value
            guard !Task.isCancelled, progressHistoryGeneration == generation else { return }
            if progressHistory != snapshot {
                progressHistory = snapshot
            }
            if progressSignature != Optional(snapshot.signature) {
                progressSignature = snapshot.signature
            }
        }
    }

    /// A single bounded lookup for today's optional readiness check-in; the
    /// check-in sheet still needs the live SwiftData row to prefill its fields.
    @MainActor
    private func reloadTodayReadiness() {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        var descriptor = FetchDescriptor<ReadinessEntry>(
            predicate: #Predicate { $0.date >= start && $0.date < end },
            sortBy: [SortDescriptor(\ReadinessEntry.date, order: .reverse)])
        descriptor.fetchLimit = 1
        todayReadiness = (try? modelContext.fetch(descriptor))?.first
    }
}
