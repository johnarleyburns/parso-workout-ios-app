import Foundation
import Testing
import CadencePhoneFeatures
import CadenceWorkoutFeatures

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

    @Test func prMomentSharesLazyTransferableInsteadOfRenderingInBody() throws {
        let session = try source("Cadence/Cadence/Features/Train/SessionView+RedesignUI.swift")
        #expect(session.contains("ShareLink(item: PRSharePayload(event: event, unit: settings.unit),"))
        #expect(session.contains("preview: SharePreview("))
        let moment = try chunk(session, from: "func prMomentCard", to: "func exerciseCardView")
        #expect(!moment.contains("ShareCardRenderer"))
        #expect(moment.contains("preview: SharePreview("))
        let timeline = try source("Cadence/Cadence/Features/Progress/PRTimelineView.swift")
        #expect(timeline.contains("struct PRSharePayload: Transferable"))
        #expect(!timeline.contains("private struct PRSharePayload"))
    }

    @Test func numberFormattersAreCachedAndNotReallocatedPerRow() throws {
        let workout = try source("CadenceCore/Sources/CadenceWorkoutFeatures/Format.swift")
        #expect(workout.contains("private final class DecimalFormatterCache: @unchecked Sendable"))
        #expect(workout.contains("private static let decimalFormatterCache"))
        #expect(workout.contains("private static func formatDecimal("))
        #expect(workout.components(separatedBy: "formatDecimal(value").count - 1 >= 3)
        let shared = try source("CadenceCore/Sources/CadenceFeatures/Format.swift")
        #expect(shared.contains("private final class IntegerFormatterCache: @unchecked Sendable"))
        #expect(shared.contains("private static let integerFormatterCache"))
        #expect(shared.contains("integerFormatterCache.string(value)"))
    }

    @Test func tabletPlanColumnResolvesExerciseMapOnce() throws {
        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        let column = try chunk(layout, from: "var strengthTabletPlanColumn", to: "var strengthPlanElapsedSubtitle")
        #expect(column.contains("let exercisesByID = strengthPlanExercisesByID()"))
        #expect(column.contains("exercisesByID[row.id]"))
        #expect(!column.contains("strengthPlanExercisesByID()[row.id]"))
    }

    @Test func watchTodaySetsBuildsRowsAndGroupsOncePerBody() throws {
        let view = try source("Cadence/Cadence Watch App Watch App/WatchTodaySetsViews.swift")
        #expect(view.contains("private static func groupedRows"))
        let body = try chunk(view, from: "var body: some View", to: "private var emptyState")
        #expect(body.components(separatedBy: "model.sessionSetRows()").count - 1 == 1)
        #expect(body.contains("let groups = Self.groupedRows(rows)"))
        #expect(view.components(separatedBy: "model.sessionSetRows()").count - 1 == 1)
    }

    @Test func routineEditorAndMuscleDetailAvoidMainHistoryAndCatalogScans() throws {
        let editor = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
        let suggest = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+SuggestExercise.swift")
        #expect(!editor.contains("@Query"))
        #expect(!suggest.contains("@Query"))
        #expect(suggest.contains("Task.detached(priority: .userInitiated)"))
        #expect(suggest.contains("WorkoutRepository.allExercises(background)"))
        #expect(suggest.contains("SuggestedExerciseRequestFactory.make("))
        let routine = try chunk(editor, from: ".task {", to: "private var repSchemeSummary")
        #expect(routine.contains("Task.detached(priority: .utility)"))
        #expect(routine.contains("WorkoutRepScheme.lastUsed(in: sessions)"))
        #expect(editor.contains("ExerciseCatalogSnapshot.exercise(named: name, in: context)"))

        let muscle = try source("Cadence/Cadence/Features/Home/HomeMuscleHistory.swift")
        let detail = try chunk(muscle, from: "struct HomeMuscleDetailSheet", to: "private func repsLabel")
        #expect(!detail.contains("@Query"))
        #expect(detail.contains("SuggestedExerciseRequestFactory.makeAsync("))
        #expect(detail.contains("ExerciseCatalogSnapshot.exercise(named: name, in: modelContext)"))
        #expect(!detail.contains("allExercises.first"))

        let planSuggest = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+SuggestExercise.swift")
        #expect(planSuggest.contains("SuggestedExerciseRequestFactory.makeAsync("))
        #expect(planSuggest.components(separatedBy: "SuggestedExerciseRequestFactory.make(").count - 1 == 0)
    }

    @Test func addExerciseCombinesRequestAndShownExclusions() throws {
        let sheet = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift")
        #expect(sheet.components(separatedBy: "shownIDs.union(request.excludingCandidateIDs)").count - 1 == 2)
        #expect(!sheet.contains("let excluded = shownIDs\n"))
    }

    @Test func swapNearMatchOpensDetailInsteadOfSwappingImmediately() throws {
        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift")
        let match = try chunk(picker, from: "Found a good match", to: "usesFindLayout && trimmedQuery.isEmpty")
        #expect(match.contains("action == .swap"))
        #expect(match.contains("String(localized: \"Details\")"))
        #expect(match.contains("if isFind || action == .swap {"))
        #expect(match.contains("path.append(.exercise(match.id))"))
        #expect(match.contains("} else {\n                                    pick(match)"))
        #expect(!match.contains("if action == .swap {\n                                    pick(match)"))
    }

    @Test func setEntryDetailsResetBetweenExercises() throws {
        let card = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        #expect(card.contains(".onChange(of: draft.exerciseID)"))
        #expect(card.contains("showsExerciseDetails = false"))
    }

    @Test func easyYogaOpensTheBeginnerChairRoutine() throws {
        #expect(RecoveryOptionsPresenter.easyYogaPlanID == "chair-yoga")
        let start = try source("Cadence/Cadence/Features/Yoga/YogaStartView.swift")
        #expect(start.contains("var preferredPlanID: String? = nil"))
        #expect(start.contains("plans.first(where: { $0.id == preferredPlanID })"))
        let home = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(home.contains("yogaPreferredPlanID: String?"))
        let sheet = try source("Cadence/Cadence/Features/Home/RecoveryOptionsView.swift")
        #expect(sheet.contains("yogaPreferredPlanID = RecoveryOptionsPresenter.easyYogaPlanID"))
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(dashboard.contains("preferredPlanID: yogaPreferredPlanID"))
        #expect(dashboard.contains("onDismiss: { yogaPreferredPlanID = nil }"))
    }

    @Test func alwaysScrollTickerMovesEvenWhenLabelFits() throws {
        #expect(WatchTickerPresentation.offset(elapsed: 1, textWidth: 40,
                                              available: 104) == 0)
        #expect(WatchTickerPresentation.offset(elapsed: 1, textWidth: 40,
                                              available: 104, alwaysScroll: true) == -28)
        let ticker = try source("Cadence/Cadence Watch App Watch App/WatchTickerTitle.swift")
        #expect(ticker.components(separatedBy: "alwaysScroll: alwaysScroll").count - 1 == 2)
        let pages = try source("Cadence/Cadence Watch App Watch App/WatchStrengthPages.swift")
        #expect(!pages.contains("subtitle: \"Find Exercise\""))
        #expect(pages.contains("subtitle: String(localized: \"Next set\")"))
    }
}
