import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    var body: some View {
        dashboardWithStartHandlers
            .onChange(of: active.finishedSummary != nil) { _, shown in
                if shown {
                    ContributionCoordinator.recordWorkoutCompleted()
                    // A strength workout just finished — refresh the (decoupled) coach
                    // snapshot so Home reflects it when the user returns.
                    if let id = active.finishedSummary?.session?.id {
                        homeJustSavedWorkoutID = id
                        homeJustSavedDayKey = Self.dayString()
                    }
                    // One notification refreshes Home and every mounted tab
                    // (Progress/Calendar) that no longer relies on @Query.
                    NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
                }
            }
            .onChange(of: active.isActive) { _, isActive in
                // Starting/resuming another workout supersedes the finished
                // workout's "View summary" prompt.
                if isActive { clearHomeJustSavedWorkout() }
            }
            // Recompute the coach pipeline off the render/tap path, only when history
            // or coach-relevant settings actually change.
            .task(id: TodayDisplayRestoreID(dayKey: Self.dayString(), isToday: surface == .today)) {
                guard surface == .today else { return }
                todayDisplayRestoreState = .restoring
                await restoreTodayDisplayCacheImmediately()
                todayDisplayRestoreState = .finished
            }
            .task(id: HomeActivityTaskIdentity(
                historyRefreshToken: historyRefreshToken,
                sessionCount: homeHistorySnapshot.sessionCount,
                cardioCount: homeHistorySnapshot.cardioCount,
                sessionsStamp: homeHistorySnapshot.sessionsStamp,
                cardioStamp: homeHistorySnapshot.cardioStamp,
                passiveSamples: passiveSamples,
                userAge: settings.userAge,
                maximumHROverride: settings.cardioMaximumHROverride,
                scheduledWorkouts: scheduledWorkoutTaskSignatures)) {
                // Let the first interactive frame render before walking the
                // historical SwiftData relationships for these compact rows.
                await Task.yield()
                await refreshWeeklyIntentSnapshot()
                await refreshHomeActivitySnapshot()
                // One coherent publish after both value projections land. The
                // two intermediate publishes used to rebuild the dashboard and
                // Watch snapshot twice per refresh and churn dependent tasks.
                publishCachedDashboard()
                refreshWatchTodayPlanIfNeeded()
            }
            .onChange(of: todaySuggestedPlan?.id) { _, _ in
                // Watch Suggest mirrors the phone's generated Today plan.
                guard coachSnapshotReady, let plan = todaySuggestedPlan else { return }
                model.updateWatchTodayPlan(watchTodayPlan(
                    from: coachDecision, suggestedStrength: plan))
            }
            .modifier(WatchCoachRefreshModifier(action: refreshWatchCoachSuggestion))
            .modifier(WatchCardioRefreshModifier(action: refreshWatchCardioSuggestion))
            .onChange(of: historyRefreshToken) { _, _ in
                // The token is only a wake-up. Invalidate solely when the
                // semantic suggestion key proves the inputs changed; the hero
                // record is replaced atomically by the fingerprint-driven
                // recompute, never deleted here.
                // A stale plan stays visible until the replacement is published.
                guard todaySuggestedPlan != nil || suggestedWorkoutTask != nil else { return }
                Task {
                    // Key is rebuilt on a background context; a stale or
                    // cancelled result never invalidates or publishes.
                    guard let snapshot = await loadTodaySuggestionLaunchSnapshot(),
                          !Task.isCancelled,
                          todaySuggestionRenderedKey != snapshot.earlyKey else { return }
                    model.invalidateWatchCoachSuggestion()
                    if surface == .today {
                        Task { await HomeTodayCache.suggestionStore.invalidate() }
                    }
                    // A completion invalidates the request snapshot as well as
                    // the rendered plan. The detached solver may still be running;
                    // cancel it and invalidate its generation so its pre-completion
                    // result cannot repopulate Today.
                    cancelSuggestedWorkoutGeneration()
                }
            }
            .coachOverrideConfirmation(
                pending: $pendingAddGapsDeficits,
                guardrails: { CoachOverrideGuardrails.describe(from: coachSnapshot.optimizedPlan.diagnostics) },
                onConfirm: { confirmAddGaps() })
    }

    /// Keeps the notification/start modifiers in their own expression so the
    /// SwiftUI type checker does not have to solve the entire body at once.
    private var dashboardWithStartHandlers: some View {
        dashboardWithSchedulePresentation
            .alert("Schedule", isPresented: Binding(
                get: { scheduleActionError != nil },
                set: { if !$0 { scheduleActionError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(scheduleActionError ?? "")
            }
    }

    private var dashboardWithSchedulePresentation: some View {
        dashboardWithLifecycleHandlers
            .sheet(item: $rescheduleTarget) { target in
                OccurrenceRescheduleView(target: target) {
                    rescheduleTarget = nil
                }
                .environment(\.modelContext, context)
            }
            .fullScreenCover(item: $scheduledYogaLaunch) { launch in
                NavigationStack {
                    YogaRoutinePlayerView(plan: launch.plan, catalog: launch.catalog) {
                        _ = try? ScheduledWorkoutStore.markCompleted(
                            recordID: launch.recordID,
                            in: context,
                            occurrenceDayKey: launch.occurrenceDayKey.isEmpty
                                ? nil : launch.occurrenceDayKey)
                        NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                                        object: launch.recordID)
                        scheduledYogaLaunch = nil
                    }
                }
            }
    }

    private var dashboardWithLifecycleHandlers: some View {
        dashboardWithEventHandlers
            .task { await loadInitialHealthData() }
            .onAppear { applyThisWeekSectionIfNeeded() }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active else { return }
                let today = Self.dayString()
                if homeJustSavedDayKey != today { clearHomeJustSavedWorkout() }
                if settings.lastCoachComputeDay != today {
                    settings.lastCoachComputeDay = today
                    historyRefreshToken = UUID()
                }
                if contributionPromptAllowed { contributions.evaluate() }
                if CadencePlatformRequestStore.consumeStartWorkout() {
                    NotificationCenter.default.post(name: .cadenceStartTodaysWorkout, object: nil)
                }
                if let request = CadencePlatformRequestStore.consumeLogSet() {
                    NotificationCenter.default.post(name: .cadenceLogSetRequested, object: request)
                }
                applyThisWeekSectionIfNeeded()
            }
            .onChange(of: weeklyDetailSelection) { _, next in
                // This is page UI state, not workout data. Persist only the
                // user's disclosure tap so returning to This Week restores the
                // exact set of sections they left open.
                next.persist()
            }
            .onChange(of: settings.coachSchedulePreferences) { _, _ in
                // Goals change the tracked-group denominator, the per-muscle
                // set goal and the cardio target. Rebuild the cached dashboard
                // so Home's rings, coverage and Watch snapshot update as soon
                // as the Goals sheet closes.
                publishCachedDashboard()
            }
    }

    /// Event and start-handoff receivers live in their own expression so the
    /// SwiftUI type checker never has to solve the whole Home modifier chain at
    /// once. Adding one notification observer previously hit the type-check
    /// timeout in this file.
    private var dashboardWithEventHandlers: some View {
        dashboardContent
            .onReceive(NotificationCenter.default.publisher(for: .workoutHistoryChanged)) { _ in
                // A past workout's date was edited (SessionView). The coach signature
                // keys on counts + token, not per-session dates, so bump the token to
                // recompute the snapshot / "This Week" strip without an app relaunch.
                markWorkoutHistoryChanged()
            }
            .onReceive(NotificationCenter.default.publisher(for: .workoutVolumeChanged)) { note in
                let now = Date()
                guard let change = note.object as? WorkoutVolumeChange,
                      change.date >= WeeklyStats.weekStart(now: now),
                      change.date <= now
                else { return }
                for (group, delta) in change.delta {
                    liveVolumeDelta[group, default: 0] += delta
                }
                // While the workout cover is up, Home is hidden and the finish
                // path's historyRefreshToken already republishes every
                // projection once. Never rebuild the dashboard or write the
                // Watch snapshot on each logged set.
                if active.presentedSurface == nil {
                    scheduleLiveVolumeDashboardRefresh()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .readinessCheckInChanged)) { _ in
                markWorkoutHistoryChanged()
            }
            .onReceive(NotificationCenter.default.publisher(for: .assessmentHistoryChanged)) { _ in
                markWorkoutHistoryChanged()
            }
            .onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutCreated)) { _ in
                reloadHomeScheduledWorkouts()
                resetHomePresentationsAfterScheduleSave()
            }
            .onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutChanged)) { _ in
                // Reload the explicit schedule snapshot; clear any stale start
                // target so an edited schedule cannot resume an old snapshot.
                scheduledWorkoutBeingStarted = nil
                reloadHomeScheduledWorkouts()
                Task { @MainActor in
                    await Task.yield()
                    refreshWatchTodayPlanIfNeeded()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .scheduledWorkoutStartRequested)) { note in
                guard let request = note.object as? ScheduledWorkoutStartRequest else { return }
                path = NavigationPath()
                workoutControlsPresented = false
                strengthDraftPresented = false
                consumeScheduledWorkoutStart(request)
            }
            .onReceive(NotificationCenter.default.publisher(for: .scheduledCardioStartRequested)) { note in
                guard let request = note.object as? ScheduledCardioStartRequest else { return }
                guard active.liveWorkout.active == nil else {
                    showWorkoutConflict = true
                    return
                }
                path = NavigationPath()
                workoutControlsPresented = false
                strengthDraftPresented = false
                start(WorkoutType(rawValue: request.type.rawValue) ?? .other)
            }
            .onReceive(NotificationCenter.default.publisher(for: .cadenceStartTodaysWorkout)) { _ in
                _ = CadencePlatformRequestStore.consumeStartWorkout()
                guard active.liveWorkout.active == nil else { return }
                workoutControlsPresented = false
                openTodaySuggestion()
            }
            .modifier(RoutineStartReceiver { plan in
                guard active.liveWorkout.active == nil else {
                    showWorkoutConflict = true
                    return
                }
                handleEditorStart(plan)
            })
            .onReceive(NotificationCenter.default.publisher(for: .cadenceShowTodaysPlan)) { _ in
                path.append(HomeRoute.plannedWorkouts)
            }
            .onReceive(NotificationCenter.default.publisher(for: .cadenceLogSetRequested)) { note in
                guard let request = note.object as? CadencePlatformRequestStore.LogSetRequest else { return }
                _ = CadencePlatformRequestStore.consumeLogSet()
                logPlatformSet(request)
            }
    }

    /// True once history-derived work may start: Today waits for its finite
    /// display-restore phase (success, no file, corrupt file and read errors all
    /// finish it); dedicated weekly tabs never wait.
    var displayRestoreComplete: Bool {
        todayDisplayRestoreState.permitsHydration(isToday: surface == .today)
    }

    /// Applies a Today → weekly-tab ring tap: expand the requested section and
    /// hand the scroll target to the dashboard's `ScrollViewReader`.
    func applyThisWeekSectionIfNeeded() {
        guard surface != .today,
              let destination = CadencePlatformRequestStore.consumeThisWeekSection() else { return }
        withAnimation(reduceMotion ? nil : CadenceMotion.emphasis) {
            weeklyDetailSelection.select(destination.detailMode)
        }
        weekScrollTarget = destination.detailMode
    }

    /// The coach's advisory Watch Today projection with any workout the user
    /// scheduled for today for themselves layered on top (NFR-8: a scheduled
    /// session wins a same-modality tie; a different-modality coach suggestion
    /// still shows as a second row rather than being suppressed).
    func watchTodayPlan(from decision: CoachDecision, suggestedStrength: EditablePlan?) -> WatchSync.TodayPlan {
        let base = CoachWatchTodayBridge.todayPlan(from: decision, suggestedStrength: suggestedStrength)
        let snapshots = scheduledWorkouts.map(ScheduledWorkoutSnapshot.init(record:))
        return ScheduledWatchTodayBridge.todayPlan(coach: base,
                                                   records: snapshots,
                                                   payloads: scheduledPayloads())
    }

    /// A schedule can be created from a nested routine, plan, or cardio setup
    /// on Home. Clear every Home-owned presentation layer so the user lands
    /// back on Home after saving; leave Home's stack intact from other tabs.
    func resetHomePresentationsAfterScheduleSave() {
        guard rootTabSelection.wrappedValue == .home else { return }
        path = NavigationPath()
        workoutControlsPresented = false
        strengthDraftPresented = false
        scheduledWorkoutBeingStarted = nil
        workoutEditorPlan = nil
        suggestedWorkoutPlan = nil
        quickLiftPresented = false
        strengthRoutinesPresented = false
        pendingQuickLiftStart = nil
        pendingStrengthStartEditable = nil
        cardioGoalFor = nil
        intervalType = nil
        timerCardioSetup = nil
        suggestedCardio = nil
        todayCardioReviewPresented = false
        Task { @MainActor in
            await Task.yield()
            refreshWatchTodayPlanIfNeeded()
        }
    }

    func refreshWatchTodayPlanIfNeeded() {
        guard coachSnapshotReady else { return }
        model.updateWatchTodayPlan(watchTodayPlan(from: coachDecision,
                                                  suggestedStrength: todaySuggestedPlan))
    }

    /// Coalesces set-save volume deltas into one dashboard republish when Home
    /// is actually visible (e.g. logged from Watch while minimized). While the
    /// workout cover is up the finish path republishes once instead.
    func scheduleLiveVolumeDashboardRefresh() {
        dashboardRefreshTask?.cancel()
        dashboardRefreshTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled, active.presentedSurface == nil else { return }
            publishCachedDashboard()
        }
    }
}

/// Receives Find's routine "Start" hand-off; a separate modifier keeps
/// `HomeView.body` type-checkable.
private struct RoutineStartReceiver: ViewModifier {
    let onStart: (EditablePlan) -> Void

    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: .cadenceStartRoutinePlan)) { note in
            if let plan = note.object as? EditablePlan { onStart(plan) }
        }
    }
}


/// Leaf observer that republishes Home when the root workout cover minimizes.
/// Kept out of the large dashboard modifier chain for type-checker stability.
struct HomeSurfaceVisibilityObserver: View {
    @Environment(ActiveWorkoutModel.self) private var active
    let onVisible: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onChange(of: active.presentedSurface == nil) { _, homeVisible in
                guard homeVisible else { return }
                onVisible()
            }
    }
}
