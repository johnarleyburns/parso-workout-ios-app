import Foundation
import Testing

/// Second-pass source-level guards for the remaining periodic MainActor work:
/// Watch HR write amplification, idle ActivityKit reconciliation, interval
/// parent redraws, and Progress body-side history projections.
struct SecondPassMainActorPlagueTests {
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

    @Test func watchHRPersistenceDoesNotCommitSwiftDataPerBatch() throws {
        let recorder = try source("CadenceCore/Sources/CadencePhoneFeatures/PhoneStrengthHeartRateRecorder.swift")
        #expect(recorder.contains("minimumFlushInterval: TimeInterval = 60"))
        #expect(recorder.contains("maximumBufferedSamples = 120"))
        #expect(recorder.contains("guard unflushed > 0 || persistencePending else { return true }"))
        #expect(recorder.contains("hasUnflushedSamples"))
        let model = try source("Cadence/Cadence/App/AppModel.swift")
        let persist = try chunk(model,
                                from: "private func persistWatchObservations(",
                                to: "/// Normal Finish: ask the Watch to flush")
        #expect(!persist.contains("return recorder.flush()"),
                "a Watch batch must not force a main-actor SwiftData commit")
        #expect(persist.contains("!recorder.persistencePending && !recorder.hasUnflushedSamples"))
        #expect(persist.contains("Duplicate finalization replay"))

        let rootTab = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(rootTab.contains("active.heartRateRecorder?.flush()"),
                "leaving the foreground must commit buffered HR once")
    }

    @Test func initialHealthLoadRunsOnceAndPublishesOnlyChangedValues() throws {
        let view = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(view.contains("initialHealthLoadStarted"))
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(dashboard.contains("func loadInitialHealthData() async"))
        #expect(dashboard.contains("guard !initialHealthLoadStarted else { return }"))
        #expect(dashboard.contains("if today != loadedToday"))
        #expect(dashboard.contains("if activityTrend != loadedTrend"))
        #expect(dashboard.contains("if passiveSamples != loadedReadiness"))
        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(lifecycle.contains(".task { await loadInitialHealthData() }"))
        let navigation = try chunk(dashboard,
                                   from: "private var dashboardNavigation: some View",
                                   to: ".sheet(isPresented: $logPickerPresented)")
        #expect(!navigation.contains(".task {"),
                "the launch health task must live outside the AnyView navigation wrapper")
    }

    @Test func idleRootHeartbeatDoesNotTouchActivityKit() throws {
        let rootTab = try source("Cadence/Cadence/App/RootTabView.swift")
        let heartbeat = try chunk(rootTab,
                                  from: ".onReceive(heartbeatTimer)",
                                  to: ".onChange(of: selection)")
        #expect(heartbeat.contains("if active.isActive"))
        #expect(heartbeat.contains("if model.phoneCardio.session != nil"))
        #expect(!heartbeat.contains("reconcile(\n                    workoutIsActive: false"),
                "idle 5 s pulses must not poll ActivityKit via synchronous IPC")
        #expect(!heartbeat.contains("hasPhoneCardioSession: false"))
    }

    @Test func intervalRootDoesNotObserveTickDerivedRunnerState() throws {
        let view = try source("Cadence/Cadence/Features/Intervals/IntervalView.swift")
        let runnerView = try chunk(view,
                                   from: "private var runnerView: some View",
                                   to: "// MARK: Loop")
        for forbidden in ["runner.elapsed", "runner.phaseRemaining", "runner.overallRemaining",
                          "runner.colorState", "runner.phaseLabel", "runner.phaseKind",
                          "liveAvgHR", "liveZone", "stateInk", "model.location.fixes",
                          "model.hrm.currentBPM", "CoachSaysView(context:"] {
            #expect(!runnerView.contains(forbidden),
                    "interval root must not read tick-derived `\(forbidden)`")
        }
        #expect(runnerView.contains("IntervalPhaseReadout"))
        #expect(runnerView.contains("IntervalCoachSaysHost"))
        #expect(runnerView.contains("IntervalRouteReadout"))
        let leaves = try source("Cadence/Cadence/Features/Intervals/IntervalLiveLeaves.swift")
        #expect(leaves.contains("final class IntervalHRTracker"))
        #expect(leaves.contains("struct IntervalPhaseReadout"))
        #expect(leaves.contains("struct IntervalHRReadout"))
        #expect(leaves.contains("struct IntervalPhaseBackground"))
    }

    @Test func liveCoachSaysAndWallClockDoNotRedrawEverySecond() throws {
        let wallClock = try source("Cadence/Cadence/Features/Shared/WallClockLabel.swift")
        #expect(wallClock.contains("TimelineView(.periodic(from: .now, by: 60))"))
        for path in [
            "Cadence/Cadence/Features/Cardio/RecordCardioView.swift",
            "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift",
            "Cadence/Cadence/Features/Cardio/SwimRecordView.swift",
        ] {
            let text = try source(path)
            #expect(text.contains("TimelineView(.periodic(from: .now, by: 60))"),
                    "\(path) Coach says host must use a minute-bucket timeline")
        }
    }

    @Test func preWorkoutHRGateLeavesOwnLiveObservations() throws {
        let view = try source("Cadence/Cadence/Features/Shared/PreWorkoutHRView.swift")
        #expect(!view.contains("@Environment(AppModel"))
        #expect(!view.contains("@Query"))
        #expect(!view.contains("freshnessTick"))
        #expect(!view.contains("while !Task.isCancelled"))
        #expect(!view.contains("watchHRRelay"))
        #expect(view.contains("PreWorkoutHRStrapRow()"))
        #expect(view.contains("PreWorkoutHRWatchCard("))
        #expect(view.contains("PreWorkoutHRActions("))
        #expect(view.contains("Spacer(minLength: 12).frame(maxHeight: 40)"))
        let leaves = try source("Cadence/Cadence/Features/Shared/PreWorkoutHRLeaves.swift")
        #expect(leaves.contains("struct PreWorkoutHRStrapRow"))
        #expect(leaves.contains("struct PreWorkoutHRWatchCard"))
        #expect(leaves.contains("struct PreWorkoutHRIntensityEstimate"))
        #expect(leaves.contains("struct PreWorkoutHRActions"))
        #expect(leaves.contains("prehr.watchBPM"))
        #expect(leaves.contains("prehr.start"))
    }

    @Test func activeStrengthSessionDoesNotObservePeopleWithQuery() throws {
        let view = try source("Cadence/Cadence/Features/Train/SessionView.swift")
        #expect(!view.contains("@Query(sort: \\Person.name) var allPeople"))
        #expect(view.contains("@State var allPeople: [Person] = []"))
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(actions.contains("func reloadSessionPeople()"))
        #expect(actions.contains("context.fetch(FetchDescriptor<Person>"))
        let support = try source("Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift")
        #expect(support.contains("reloadSessionPeople()"))
    }

    @Test func homeHistoryIsExplicitlyMirroredNotQueriedByTheRootView() throws {
        let view = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(!view.contains("@Query"))
        #expect(view.contains("@State var sessions: [WorkoutSession] = []"))
        #expect(view.contains("@State var scheduledWorkouts: [ScheduledWorkout] = []"))
        let mirror = try source("Cadence/Cadence/Features/Home/HomeHistoryMirror.swift")
        #expect(mirror.contains("func reloadHomeHistoryRecords()"))
        #expect(mirror.contains("struct HomeHistorySnapshot"))
        #expect(mirror.contains("predicate: #Predicate { $0.endedAt == nil && $0.deletedAt == nil }"))
        #expect(mirror.contains("Task.detached"))
        #expect(mirror.contains("let bg = ModelContext(container)"))
        #expect(!mirror.contains("sessions = loadedSessions"))
        #expect(!mirror.contains("cardio = (try? context.fetch"))
        #expect(!mirror.contains("mindfulnessSessions = (try? context.fetch"))
        #expect(mirror.contains("FetchDescriptor<ScheduledWorkout>"))
        #expect(mirror.contains("func reloadHomeScheduledWorkouts()"))
        let actions = try source("Cadence/Cadence/Features/Home/HomeView+Actions.swift")
        #expect(actions.contains("reloadHomeHistoryRecords()\n            historyRefreshToken = UUID()"))
        #expect(actions.contains("NotificationCenter.default.post(name: .workoutHistoryChanged"))
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(dashboard.contains("initialHealthLoadStarted = true\n        reloadHomeHistoryRecords()"))
        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(lifecycle.contains("for: .scheduledWorkoutChanged"))
        #expect(lifecycle.contains("reloadHomeScheduledWorkouts()"))
    }

    @Test func justSavedSummaryPromptIsOneShotAndClears() throws {
        let presentation = try source("Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift")
        #expect(presentation.contains("func clearHomeJustSavedWorkout()"))
        #expect(presentation.contains("clearHomeJustSavedWorkout()\n            path.append(HomeRoute.strengthSummary(id))"))
        #expect(presentation.contains("clearHomeJustSavedWorkout()\n        path.append(HomeRoute.strengthSummary(id))"))
        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(lifecycle.contains("if isActive { clearHomeJustSavedWorkout() }"))
        #expect(lifecycle.contains("if homeJustSavedDayKey != today { clearHomeJustSavedWorkout() }"))
    }

    @Test func progressWeeklyAndConsistencyProjectionsArePreparedOffMain() throws {
        let weekly = try source("Cadence/Cadence/Features/Progress/ProgressView+WeeklyProgress.swift")
        #expect(!weekly.contains("HomeWeeklyIntentProjection.make"))
        #expect(!weekly.contains("activeSessions"))
        #expect(weekly.contains("preparedWeeklySummary"))
        let view = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(!view.contains("ConsistencyHeatmapPresenter"))
        #expect(!view.contains("@Query"))
        #expect(view.contains("@State var progressHistory = ProgressHistorySnapshot.empty"))
        #expect(view.contains("preparedWeeklySummary"))
        #expect(view.contains("preparedConsistencySummary"))
        #expect(view.contains("reloadProgressRecords()"))
        let mirror = try source("Cadence/Cadence/Features/Progress/ProgressHistoryMirror.swift")
        #expect(mirror.contains("func reloadProgressRecords()"))
        #expect(mirror.contains("Task.detached(priority: .utility)"))
        #expect(mirror.contains("ModelContext(container)"))
        #expect(mirror.contains("FetchDescriptor<WorkoutSession>"))
        #expect(!mirror.contains("modelContext.fetch(FetchDescriptor<WorkoutSession>"))
        let preparation = try source("Cadence/Cadence/Features/Progress/ProgressView+Preparation.swift")
        let detachedStart = try #require(preparation.range(of: "Task.detached"))
        let weeklyRange = try #require(preparation.range(of: "HomeWeeklyIntentProjection.make"))
        #expect(detachedStart.lowerBound < weeklyRange.lowerBound)
        #expect(preparation.contains("progressConsistencySummary(sessionDates: consistencyDates,"))
    }
}
