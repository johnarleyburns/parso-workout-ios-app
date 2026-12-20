import Foundation
import Testing

/// Regression guards for the Today reload/flash plague and active-workout
/// invalidation hot paths. These are source-level contracts: the Linux agent
/// has no physical device or Instruments, so they lock the dataflow properties
/// that caused periodic self-restarting tasks and 1 Hz parent redraws.
struct MainActorPlagueRegressionTests {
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

    // MARK: Today weather/task feedback loop

    @Test func weatherRefreshDoesNotFeedFetchedWeatherBackIntoTaskIdentity() throws {
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        let key = try chunk(recommendation,
                            from: "struct HomeRecommendationRefreshKey",
                            to: "extension HomeView")
        #expect(!key.contains("let weather: WorkoutWeatherSnapshot?"),
                "fetched weather must not be part of the refresh task identity")
        #expect(!key.contains("let weatherCachedAt: Date?"),
                "writing the fetch timestamp must not restart the refresh task")
        #expect(key.contains("let weatherRefreshSlot: Int"))
        #expect(key.contains("let weatherRetryToken: UUID"))
        #expect(key.contains("let weatherAuthorized: Bool"))

        let refresh = try source("Cadence/Cadence/Features/Home/HomeView+RecommendationRefresh.swift")
        #expect(!refresh.contains("homeCoachPresentation.revision"),
                "presentation revision churn must not drop a weather result")
        #expect(refresh.contains("if homeCoachWeatherFetchState != .checking"))
        #expect(refresh.contains("if homeCoachWeatherFetchState != nextState"))
        #expect(refresh.contains("if recommendationState.weather != weather"))
        #expect(refresh.contains("if homeCoachWeatherCachedAt != nextCachedAt"))
        #expect(refresh.contains("if currentIsValid"),
                "a still-valid weather snapshot must not re-enter the checking state")
        #expect(refresh.contains("func retryHomeWeather()"))
        #expect(refresh.contains("homeWeatherRetryToken = UUID()"))

        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("onRetryWeather: { retryHomeWeather() }"))
    }

    // MARK: Today projection/render pipeline

    @Test func projectionKeyIsPrimitiveAndHistoryWorkIsContentCached() throws {
        let cache = try source("Cadence/Cadence/Features/Home/HomeView+TodayProjectionCache.swift")
        let projectionKey = try chunk(cache,
                                      from: "struct HomeCoachProjectionRefreshKey",
                                      to: "struct HomeCoachHistoryComputeKey")
        #expect(!projectionKey.contains("let dashboard: HomeDashboardState?"))
        #expect(!projectionKey.contains("let weeklyIntent: HomeWeeklyIntentSnapshot?"))
        #expect(projectionKey.contains("let cardioTargetMinutes: Double"))
        #expect(projectionKey.contains("let yogaMinutes: Int"))

        let historyKey = try chunk(cache,
                                   from: "struct HomeCoachHistoryComputeKey",
                                   to: "extension HomeView")
        #expect(historyKey.contains("let historyToken: UUID"))
        #expect(!historyKey.contains("dashboard"))
        #expect(!historyKey.contains("weatherFetchState"))
        #expect(!historyKey.contains("weatherCachedAt"))
        #expect(cache.contains("if cachedCoachHistoryKey == historyKey, let cachedHistory = cachedCoachHistoryBase"))
        #expect(cache.contains("cachedCoachHistoryKey = historyKey"))
        #expect(cache.contains("cachedCoachHistoryBase = background.history"))

        let actions = try source("Cadence/Cadence/Features/Home/HomeView+Actions.swift")
        #expect(!actions.contains("dashboardActivityReady = false"),
                "history refresh must not flip the settled dashboard back to loading")
        #expect(actions.contains("if !dashboardActivityReady { dashboardActivityReady = true"))
        #expect(actions.contains("if cachedWorkoutsTodayRows != projection.today"))
        #expect(actions.contains("if cachedCompletedDayOffsets != projection.completedDayOffsets"))

        let weekly = try source("Cadence/Cadence/Features/Home/HomeView+WeeklyIntent.swift")
        #expect(!weekly.contains("publishCachedDashboard()"))
        #expect(weekly.contains("guard weeklyIntent != snapshot else { return false }"))

        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        let activityTask = try chunk(lifecycle,
                                     from: ".task(id: HomeActivityTaskIdentity(",
                                     to: "refreshWatchTodayPlanIfNeeded()")
        let weeklyCall = try #require(activityTask.range(of: "await refreshWeeklyIntentSnapshot()"))
        let activityCall = try #require(activityTask.range(of: "await refreshHomeActivitySnapshot()"))
        let publishCall = try #require(activityTask.range(of: "publishCachedDashboard()"))
        #expect(activityTask.components(separatedBy: "publishCachedDashboard()").count - 1 == 1)
        #expect(weeklyCall.lowerBound < activityCall.lowerBound)
        #expect(activityCall.lowerBound < publishCall.lowerBound)
    }

    // MARK: Active cardio screens

    @Test func activeCardioTimersAndMetricsAreIsolatedFromParents() throws {
        let ticker = try source("Cadence/Cadence/Features/Cardio/PhoneCardioTickTicker.swift")
        #expect(ticker.contains("Timer.publish(every: 1"))
        #expect(ticker.contains("Color.clear"))

        let record = try source("Cadence/Cadence/Features/Cardio/RecordCardioView.swift")
        #expect(!record.contains("private let timer = Timer.publish"))
        #expect(record.contains("PhoneCardioTickTicker"))
        #expect(record.contains("RecordCardioLiveScreen"))
        #expect(record.contains("RecordCardioMetricsView"))
        #expect(record.contains("RecordCardioElapsedView"))
        #expect(record.contains("RecordCardioHRView"))
        let recordShell = try chunk(record,
                                    from: "private struct RecordCardioLiveScreen",
                                    to: "private struct RecordCardioMetricsView")
        let recordBody = try chunk(recordShell,
                                   from: "var body: some View",
                                   to: "private var liveIntensityProfile")
        for token in ["recorder.elapsed", "recorder.distanceMeters", "recorder.currentBPM",
                      "recorder.avgHR", "recorder.zone"] {
            #expect(!recordBody.contains(token),
                    "live shell must not observe per-tick `\(token)`")
        }

        let outdoor = try source("Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift")
        #expect(!outdoor.contains("@State private var now"))
        #expect(!outdoor.contains("private let tick = Timer.publish"))
        #expect(outdoor.contains("PhoneCardioTickTicker"))
        #expect(outdoor.contains("OutdoorLiveMetricsSection"))
        #expect(outdoor.contains("OutdoorRouteMapView"))
        #expect(outdoor.contains("TimelineView(.periodic(from: .now, by: 1))"))
        let outdoorShell = try chunk(outdoor,
                                     from: "private struct OutdoorCardioLiveScreen",
                                     to: "private struct OutdoorLiveMetricsSection")
        let outdoorBody = try chunk(outdoorShell,
                                    from: "var body: some View",
                                    to: "private var liveIntensityProfile")
        for token in ["recorder?.distanceMeters", "recorder?.currentBPM", "recorder?.zone",
                      "recorder?.avgHR", "location.fixes"] {
            #expect(!outdoorBody.contains(token),
                    "outdoor live shell must not observe per-second `\(token)`")
        }
        #expect(outdoor.contains("CardioLiveMetricPresenter.metrics("))

        let swim = try source("Cadence/Cadence/Features/Cardio/SwimRecordView.swift")
        #expect(!swim.contains("@State private var now"))
        #expect(!swim.contains("private let tick = Timer.publish"))
        #expect(swim.contains("PhoneCardioTickTicker"))
        #expect(swim.contains("SwimElapsedView"))
        #expect(swim.contains("SwimLapsView"))
        #expect(swim.contains("SwimCoachSaysHost"))

        for path in [
            "Cadence/Cadence/Features/Cardio/RecordCardioView.swift",
            "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift",
            "Cadence/Cadence/Features/Cardio/SwimRecordView.swift",
        ] {
            let text = try source(path)
            #expect(text.contains("/ 60"), "\(path) must keep minute-bucketed Coach says refresh")
            #expect(!text.contains("/ 30"), "\(path) must not refresh Coach says every 30s")
            #expect(text.contains("CoachSaysView"), "\(path) must keep the Coach says card")
        }
    }

    // MARK: Calendar / summaries / root shell

    @Test func calendarProjectsOccurrencesOncePerBodyEvaluation() throws {
        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        let body = try chunk(calendar, from: "var body: some View", to: "private func monthHeader")
        #expect(body.contains("let occurrences = occurrencesByDay"))
        #expect(body.contains("let skipped = skippedOccurrences"))
        #expect(body.contains("let gridDates ="))
        #expect(body.contains("monthGrid(dates: gridDates, occurrencesByDay: occurrences)"))
        #expect(!body.contains("if !occurrencesByDay.isEmpty"))

        let grid = try chunk(calendar, from: "private func monthGrid(", to: "private func dayCell(")
        #expect(grid.contains("ForEach(dates"))
        #expect(grid.contains("dayCell(date, occurrencesByDay: occurrencesByDay)"))
        #expect(!grid.contains("month.dates(calendar:"))

        let dayCell = try chunk(calendar, from: "private func dayCell(", to: "func rescheduleOccurrence")
        #expect(dayCell.contains("occurrencesByDay: [Date: [ScheduledWorkoutOccurrence]]"))
        #expect(dayCell.contains("let dayStart = calendar.startOfDay(for: date)"))

        let agenda = try source("Cadence/Cadence/Features/Calendar/CalendarView+Agenda.swift")
        #expect(agenda.contains("func selectedAgenda(occurrencesByDay:"))
        #expect(agenda.contains("func groupedAgenda(occurrencesByDay:"))

        let week = try source("Cadence/Cadence/Features/Home/HomeWeekDashboardSection+Workouts.swift")
        #expect(week.contains("let groupedEntries = completedEntriesByDay"))
        #expect(week.contains("ForEach(groupedEntries.indices"))
    }

    @Test func summaryUsesLazyStackAndHomeKeepsFormattingStable() throws {
        let summary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        #expect(summary.contains("LazyVStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing)"))

        let strip = try source("Cadence/Cadence/Features/Home/HomeWeeklyCompletionStrip.swift")
        #expect(strip.contains("private static let weekdayFormatter"))
        let dayLabel = try chunk(strip, from: "private func dayLabel", to: "\n}\n")
        #expect(dayLabel.contains("Self.weekdayFormatter.string(from: date)"))
        #expect(!dayLabel.contains("DateFormatter()"))

        let card = try source("Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift")
        #expect(card.contains("private func contentWidth(_ metrics: HomeCoachSlotMetrics)"))
        #expect(!card.contains("private var contentWidth: Double"))
    }

    @Test func rootWatchToastObservationIsLeafIsolated() throws {
        let rootTab = try source("Cadence/Cadence/App/RootTabView.swift")
        let rootShell = try chunk(rootTab,
                                  from: "struct RootTabView",
                                  to: "private struct WatchSyncToastHost")
        #expect(!rootShell.contains(".onChange(of: model.watchSyncState)"),
                "Watch handshake updates must be observed by the leaf host, not the root shell")
        #expect(rootShell.contains("WatchSyncToastHost()"))
        let host = try chunk(rootTab,
                             from: "private struct WatchSyncToastHost",
                             to: "private struct MinimizeTabBarOnScrollDown")
        #expect(host.contains(".onChange(of: model.watchSyncState)"))
        #expect(host.contains("watchSyncToast = toast"))
    }
}
