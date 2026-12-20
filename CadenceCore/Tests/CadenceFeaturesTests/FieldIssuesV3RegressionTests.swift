import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Regression guards for the 2026-12-19 field-fix batch: rest-alarm removal,
/// Quick Lift empty-routine/resume handoff, routine suggestion, direct Today
/// Review routing, full-page Set Entry, reliable Coach says fallback/live
/// context, and MainActor hot-path reductions.
struct FieldIssuesV3RegressionTests {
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

    // MARK: Rest alarm removal

    @Test func restAlarmFeatureIsRemovedAndLegacyPreferenceMigrates() throws {
        #expect(RestAlertMode.allCases.map(\.rawValue) == ["inAppOnly"])
        #expect(RestAlertMode(rawValue: "alarm")?.rawValue == "inAppOnly")
        let plist = try source("Cadence/Cadence/Info.plist")
        #expect(!plist.contains("NSAlarmKitUsageDescription"))
        #expect(!FileManager.default.fileExists(atPath: root().appendingPathComponent(
            "Cadence/Cadence/Features/Train/RestAlarmCoordinator.swift").path))
        #expect(!FileManager.default.fileExists(atPath: root().appendingPathComponent(
            "CadenceCore/Sources/CadencePhoneFeatures/RestAlarmPlanner.swift").path))
        let settings = try source("Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift")
        #expect(!settings.contains("restAlertMode"))
        #expect(!settings.contains("Rest alerts"))
        let sync = try source("Cadence/Cadence/Features/Train/SessionView+SetActions.swift")
        #expect(!sync.contains("AlarmKit"))
        #expect(!sync.contains("RestAlarmCoordinator"))
        #expect(sync.contains("active.restEndsAt = endsAt"))
    }

    // MARK: Quick Lift empty routine / resume

    @Test func quickLiftDefersWorkoutStartUntilBothSheetsDismiss() throws {
        let home = try source("Cadence/Cadence/Features/Home/HomeView+QuickLift.swift")
        #expect(home.contains("func launchPendingQuickLiftIfNeeded()"))
        #expect(home.contains("pendingQuickLiftStart"))
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(dashboard.contains(".sheet(isPresented: $quickLiftPresented, onDismiss: launchPendingQuickLiftIfNeeded)"))
        #expect(dashboard.contains("pendingQuickLiftStart = QuickLiftStartRequest(plan: plan, ladder: ladder)"))
        let quick = try source("Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift")
        #expect(quick.contains(".sheet(item: $activeSheet, onDismiss: deliverPendingStart)"))
        #expect(quick.contains("pendingStart = request"))
        #expect(quick.contains("func deliverPendingStart()"))
        let model = try source("CadenceCore/Sources/CadencePhoneFeatures/ActiveWorkoutModel.swift")
        #expect(model.contains("representTask"))
        #expect(model.contains("if sameSessionShown"))
        #expect(model.contains("self.presentedSurface = .session(session)"))
    }

    // MARK: Routine suggestion

    @Test func workoutRoutinesOffersCoachSuggestionThroughBackgroundPipeline() throws {
        let view = try source("Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift")
        #expect(view.contains("quickLift.suggestRoutine"))
        #expect(view.contains("Suggest a Routine"))
        #expect(view.contains("func suggestRoutine()"))
        #expect(view.contains("TodaySuggestionLaunchBuilder.load("))
        #expect(view.contains("allowAnyHistory: true"))
        #expect(view.contains("CoachSuggestionService.generate(from: coachSnapshot)"))
        #expect(view.contains("Task.detached"))
        #expect(view.contains("quickLift.suggestRoutine.loading"))
        #expect(view.contains("Couldn't suggest a routine"))
        #expect(view.contains("case .suggested"))
        #expect(view.contains("RoutineDetailView(plan: plan, onStart:"))
        let builder = try source("CadenceCore/Sources/CadencePhoneFeatures/TodaySuggestionLaunchBuilder.swift")
        #expect(builder.contains("allowAnyHistory: Bool = false"))
        #expect(builder.contains("allowAnyHistory || strengthHistoryCount == 0 || strengthHistoryCount >= 2"))
    }

    // MARK: Today Review direct route

    @Test func todayReviewRoutesDirectlyToPlanOrCardioOverview() throws {
        let wiring = try source("Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift")
        #expect(wiring.contains("startHomeRecommendation(recommendation)"))
        #expect(!wiring.contains("homeCoachReviewRecommendation"))
        let home = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(!home.contains("homeCoachReviewRecommendation"))
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(!dashboard.contains("homeCoachReviewRecommendation"))
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("workoutEditorPlan = plan"))
        #expect(recommendation.contains("startOutdoorWithGoal(type)"))
        #expect(recommendation.contains("launchSuggestedCardio(suggestion)"))
    }

    // MARK: Full-page set entry

    @Test func setEntryIsAFullPageTitledSetEntryInEveryLocale() throws {
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains(".fullScreenCover(item: $setEditorPresentation"))
        #expect(!rendering.contains(".sheet(item: $setEditorPresentation"))
        let editor = try source("Cadence/Cadence/Features/Train/InlineSetEditorView.swift")
        #expect(editor.contains(".navigationTitle(Text(\"Set Entry\"))"))
        #expect(!editor.contains("presentationDetents"))
        #expect(!editor.contains("presentationDragIndicator"))
        let panels = try source("Cadence/Cadence/Features/Train/InlineSetEditorView+Panels.swift")
        #expect(!panels.contains("var detents"))
        #expect(!panels.contains("SetEditorSheetDetent"))

        let raw = try source("Cadence/Cadence/Localizable.xcstrings")
        let object = try JSONSerialization.jsonObject(with: Data(raw.utf8))
        let strings = ((object as? [String: Any])?["strings"] as? [String: Any]) ?? [:]
        let entry = try #require(strings["Set Entry"] as? [String: Any])
        let localizations = try #require(entry["localizations"] as? [String: Any])
        for locale in ["en", "en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"] {
            let unit = try #require((localizations[locale] as? [String: Any])?["stringUnit"] as? [String: Any],
                                    "Set Entry missing \(locale)")
            #expect(!((unit["value"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: Coach says deterministic fallback and live wiring

    @Test func coachSaysFallsBackToGroundedFactsAndNeverClaimsUnavailableWithFacts() throws {
        let context = CoachSaysContext(
            surface: .cardio,
            facts: ["Activity: Run.", "Elapsed: 00:30.", "Distance: 0.1 km."],
            refreshKey: "0",
            cacheKeyUsesFacts: false)
        let fallback = CoachSaysComposer.deterministicText(for: context)
        #expect(!fallback.isEmpty)
        #expect(fallback.contains("Run"))
        #expect(fallback.contains("00:30"))
        #expect(fallback.contains("0.1 km"))
        #expect(CoachSaysComposer.isSpecific(fallback, facts: context.facts, surface: context.surface))

        let metaOnly = CoachSaysContext(
            surface: .summary,
            facts: ["Status: the workout is finished. Do not give next-set instructions."])
        #expect(CoachSaysComposer.deterministicText(for: metaOnly).isEmpty)

        let view = try source("Cadence/Cadence/Features/Shared/CoachSaysView.swift")
        #expect(view.contains("CoachSaysComposer.deterministicText(for: context)"))
        #expect(view.contains("else if !fallback.isEmpty"))
        #expect(view.contains("CoachSaysGenerator.text(for: context)"))
        #expect(view.contains("unavailable = fallback.isEmpty"))
        #expect(!view.contains("unavailable = true\n            return"))
    }

    @Test func liveStrengthAndCardioCoachSaysUseBoundedRefreshKeys() throws {
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("CoachSaysView(context: activeStrengthCoachSaysContext)"))
        let strength = try source("Cadence/Cadence/Features/Train/SessionView+StrengthCoachSays.swift")
        #expect(strength.contains("CoachSaysContexts.strength"))
        #expect(strength.contains("refreshKey:"))
        #expect(strength.contains("Int(elapsed / 60)"))
        let contexts = try source("Cadence/Cadence/Features/Shared/CoachSaysContexts.swift")
        #expect(contexts.contains("static func strength("))
        #expect(contexts.contains("Working sets logged:"))
        for path in ["Cadence/Cadence/Features/Cardio/RecordCardioView.swift",
                     "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift",
                     "Cadence/Cadence/Features/Cardio/SwimRecordView.swift"] {
            let cardio = try source(path)
            #expect(!cardio.contains("/ 30"), "\(path) still refreshes every 30s")
            #expect(cardio.contains("/ 60"), "\(path) must bucket Coach says refreshes to a minute")
        }
    }

    // MARK: MainActor / render-path reductions

    @Test func restTimerPublishesOnlyRealEndTimeChanges() throws {
        let rest = try source("Cadence/Cadence/Features/Train/RestTimer.swift")
        #expect(rest.contains("let previousEnd = model.endsAt"))
        #expect(rest.contains("if model.endsAt != previousEnd { onChange(model.endsAt) }"))
        let session = try source("Cadence/Cadence/Features/Train/SessionView.swift")
        #expect(!session.contains("Timer.publish"))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("SessionIdleTicker"))
        #expect(!rendering.contains("onReceive(idleTimer)"))
        let ticker = try source("Cadence/Cadence/Features/Train/SessionIdleTicker.swift")
        #expect(ticker.contains("Timer.publish(every: 5"))
    }

    @Test func homeVolumeChangeDoesNotRebuildDashboardOrWatchSnapshotPerSet() throws {
        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        let start = try #require(lifecycle.range(of: "for: .workoutVolumeChanged"))
        let end = try #require(lifecycle.range(of: "for: .readinessCheckInChanged"))
        let handler = String(lifecycle[start.lowerBound..<end.lowerBound])
        #expect(!handler.contains("makeDashboard()"))
        #expect(!handler.contains("savePlatformSnapshot"))
        #expect(handler.contains("if active.presentedSurface == nil"))
        #expect(handler.contains("scheduleLiveVolumeDashboardRefresh()"))
        let helper = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(helper.contains("func scheduleLiveVolumeDashboardRefresh()"))
        #expect(helper.contains("try? await Task.sleep(for: .milliseconds(350))"))
    }

    @Test func completedDayOffsetsAreProjectedOffTheRenderPath() throws {
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        let start = try #require(content.range(of: "private var homeCompletedDayOffsets"))
        let chunk = String(content[start.lowerBound...].prefix(260))
        #expect(chunk.contains("cachedCompletedDayOffsets"))
        #expect(!chunk.contains("for session in sessions"))
        let actions = try source("Cadence/Cadence/Features/Home/HomeView+Actions.swift")
        #expect(actions.contains("HomeWeekCompletedOffsets.make("))
        #expect(actions.contains("cachedCompletedDayOffsets = projection.completedDayOffsets"))
        let cache = try source("Cadence/Cadence/Features/Home/HomeActivityCache.swift")
        #expect(!cache.contains("for session in sessions"))
        let helper = try source("CadenceCore/Sources/CadencePhoneFeatures/HomeWeekCompletedOffsets.swift")
        #expect(helper.contains("enum HomeWeekCompletedOffsets"))
        #if canImport(SwiftData)
        let offsets = HomeWeekCompletedOffsets.make(sessions: [], cardio: [], mindfulness: [], weekStart: Date())
        #expect(offsets.isEmpty)
        #endif
    }

    @Test func todayCoachProjectionRunsHistoryAggregationOffMain() throws {
        let cache = try source("Cadence/Cadence/Features/Home/HomeView+TodayProjectionCache.swift")
        #expect(cache.contains("Task.detached(priority: .utility)"))
        #expect(cache.contains("let bg = ModelContext(container)"))
        #expect(cache.contains("HomeWeeklyCoachHistory.make("))
        #expect(cache.contains("private struct HomeCoachBackgroundHistory: Sendable"))
        let start = try #require(cache.range(of: "func refreshTodayCoachProjectionCache() async"))
        let end = try #require(cache.range(of: "private struct HomeCoachBackgroundHistory"))
        let body = String(cache[start.lowerBound..<end.lowerBound])
        #expect(!body.contains("HomeWeeklyCoachHistory.make(\n            sessions: sessions"))
        let presentation = try source("Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift")
        #expect(presentation.contains("func homeCoachHistoryWithContext("))
        #expect(presentation.contains("hasEligibleHistoryOverride"))
    }

    @Test func liveVolumeRefreshIsGenerationGuardAndCancelled() throws {
        let volume = try source("Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift")
        #expect(volume.contains("liveVolumeGeneration &+= 1"))
        #expect(volume.contains("liveVolumeTask?.cancel()"))
        #expect(volume.contains("guard !Task.isCancelled else { return }"))
        #expect(volume.contains("guard liveVolumeGeneration == generation else { return }"))
        let session = try source("Cadence/Cadence/Features/Train/SessionView.swift")
        #expect(session.contains("@State var liveVolumeGeneration = 0"))
        #expect(session.contains("@State var liveVolumeTask: Task<Void, Never>?"))
    }

    @Test func rootHeartbeatAndSaveObserverDoNoIdleOrSetLoopWork() throws {
        let rootTab = try source("Cadence/Cadence/App/RootTabView.swift")
        let start = try #require(rootTab.range(of: ".onReceive(heartbeatTimer)"))
        let end = try #require(rootTab.range(of: ".onChange(of: selection)"))
        let heartbeat = String(rootTab[start.lowerBound..<end.lowerBound])
        #expect(heartbeat.contains("if model.phoneCardio.session != nil"))
        #expect(heartbeat.contains("if active.isActive"))
        #expect(!heartbeat.contains("model.syncPhoneCardioLiveActivity()\n                WorkoutLiveActivityCoordinator"))

        let appModel = try source("Cadence/Cadence/App/AppModel.swift")
        let saveStart = try #require(appModel.range(of: "cardioHistorySaveObserver = NotificationCenter.default.addObserver"))
        let tail = String(appModel[saveStart.lowerBound...])
        let observer = String(tail.prefix(1_200))
        #expect(observer.contains("guard self._active?.isActive != true else { return }"))
        #expect(observer.contains("scheduleWatchCardioHistoryPublish()"))
    }
}
