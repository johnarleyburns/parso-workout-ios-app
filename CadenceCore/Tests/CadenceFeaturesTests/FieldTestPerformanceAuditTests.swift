import Foundation
import Testing

/// Source-level locks for the 2026-12-23 readiness/performance audit. They keep
/// SwiftUI render paths free of schedule/payload expansion and keep history
/// scans and repeated partner lookups off the hot main-actor path.
struct FieldTestPerformanceAuditTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func chunk(_ text: String, from startMarker: String, to endMarker: String) throws -> String {
        let start = try #require(text.range(of: startMarker), "missing \(startMarker)")
        let tail = text[start.lowerBound...]
        let end = try #require(tail.range(of: endMarker), "missing \(endMarker)")
        return String(tail[..<end.lowerBound])
    }

    @Test func todayBodyReadsCachedScheduleAndSkippedOccurrences() throws {
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        let body = try chunk(recommendation,
                             from: "var homeTodayScheduleOrRecommendationContent",
                             to: "func todayScheduledCandidates")
        #expect(body.contains("let scheduled = cachedTodayScheduledItems"))
        #expect(body.contains("HomeTodaySchedulePresenter.featured(cachedTodaySkippedItems)"))
        #expect(!body.contains("todayScheduledItems()"))
        #expect(!body.contains("todaySkippedItems()"))
        #expect(recommendation.contains("func todayScheduleProjection"))

        let cache = try source("Cadence/Cadence/Features/Home/HomeView+TodayProjectionCache.swift")
        let refresh = try chunk(cache, from: "func refreshTodayScheduleCache()", to: "func refreshTodayCoachProjectionCache()")
        #expect(refresh.contains("let projection = todayScheduleProjection(now: Date())"))
        #expect(refresh.contains("cachedTodayScheduledItems = projection.items"))
        #expect(refresh.contains("cachedTodaySkippedItems = projection.skipped"))
        #expect(cache.contains("cachedTodaySkippedItems"))

        let view = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(view.contains("var cachedTodaySkippedItems: [HomeTodayScheduledItem] = []"))
    }

    @Test func recoveryAndMuscleGapSheetsLoadHistoryOffMain() throws {
        for path in [
            "Cadence/Cadence/Features/Home/RecoveryOptionsView.swift",
            "Cadence/Cadence/Features/Home/MuscleGroupQuickStartView.swift",
        ] {
            let view = try source(path)
            #expect(!view.contains("@Query"), "\(path) must not fetch full history on the main actor")
            #expect(view.contains("Task.detached(priority: .userInitiated)"), "\(path)")
            #expect(view.contains("ModelContext(container)"), "\(path)")
            #expect(view.contains("WorkoutRepository.allSessions(background)"), "\(path)")
            #expect(view.contains("ExerciseSuggestionExclusionStore.activeKeys(in: background)"), "\(path)")
        }
        let recovery = try source("Cadence/Cadence/Features/Home/RecoveryOptionsView.swift")
        #expect(recovery.contains("@State private var resistancePlan = RecoveryOptionsPresenter.resistancePlan()"))
        #expect(recovery.contains(".task { await refreshResistancePlan() }"))
        #expect(recovery.contains("exclusionKeys.union(lastWorkoutIDs)"))
    }

    @Test func planPartnerHistoryCachesPerExerciseLookups() throws {
        let history = try source("Cadence/Cadence/Features/Home/WorkoutPlanPartnerHistory.swift")
        #expect(history.contains("final class Index"))
        #expect(history.contains("private let recentSessionsOldestFirst"))
        #expect(history.contains("sessions.sorted { $0.date < $1.date }.suffix(20)"))
        #expect(history.contains("if let cached = historyCache[cacheKey] { return cached }"))
        #expect(history.contains("historyCache[cacheKey] = result"))
        #expect(history.contains("if let cached = generalCache[cacheKey] { return cached }"))
        #expect(history.contains("generalCache[cacheKey] = ladders"))
        #expect(history.contains("if let cached = matchingCache[cacheKey] { return cached }"))
        #expect(!history.contains("sessions\n                .sorted { $0.date < $1.date }"))

        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(editing.contains("func ensureHistoryIndex() -> WorkoutPlanPartnerHistory.Index"))
        #expect(editing.components(separatedBy: "let index = ensureHistoryIndex()").count - 1 >= 3)
        #expect(!editing.contains("WorkoutPlanPartnerHistory.history(forExerciseNamed:"))

        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        #expect(editor.contains("historyIndex?.exerciseCount == 0 && !allExercises.isEmpty"))

        let guardTest = try source("CadenceCore/Tests/CadenceFeaturesTests/WorkoutFlowLayoutGuardTests.swift")
        #expect(guardTest.contains("planEditorDoesNotRefreshOnEveryStoreNotification"))
    }

    @Test func watchYogaMediaCacheKeysAndCachesCustomPhotoData() throws {
        let media = try source("Cadence/Cadence Watch App Watch App/WatchYogaMediaView.swift")
        let cache = try chunk(media, from: "enum WatchYogaImageCache", to: "\n}\n")
        #expect(cache.contains("private static func cacheKey"))
        #expect(cache.contains("data|\\(media.mediaID)|\\(data.count)"))
        #expect(!cache.contains("if let data = media.data, let image = UIImage(data: data) { return image }"))
        let cacheLookup = try #require(cache.range(of: "if let cached = cache.object(forKey: key) { return cached }"))
        let dataDecode = try #require(cache.range(of: "image = UIImage(data: data)"))
        let cacheStore = try #require(cache.range(of: "cache.setObject(image, forKey: key)"))
        #expect(cacheLookup.lowerBound < dataDecode.lowerBound)
        #expect(dataDecode.lowerBound < cacheStore.lowerBound)
        #expect(cache.contains("return \"data|"))
    }
}
