import SwiftUI
import Combine
import StoreKit
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct RootTabView: View {
    enum Tab: Hashable {
        case home
        case calendar
        case strength
        case cardio
        case progress
        case settings
        case search
    }
    @Environment(AppSettings.self) private var settings
    @Environment(AppModel.self) private var model
    @Environment(ActiveWorkoutModel.self) private var active
    @Environment(ContributionCoordinator.self) private var contributions
    @Environment(\.modelContext) private var context
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selection: Tab = .home
    /// Keep only the selected tab mounted. SwiftUI can eagerly build offscreen
    /// TabView content, which pulled in Progress's all-history @Query and the
    /// Find catalog loader before the first Home frame appeared.
    @State private var mountedTabs: Set<Tab> = [.home]
    @State private var warmupCover = WarmupCoverController()
    @State private var weekSurface = WeekSurfacePresenter()
    @State private var activityFiles = ActivityFileInbox()
    /// Liveness heartbeat for crash/upgrade recovery (launch-blockers Phase 1e).
    /// Root-level so it keeps beating while the workout is minimized.
    private let heartbeatTimer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    /// Every ended phone workout lands on Home. Persist the final session state
    /// first; Done never leaves the app on whatever tab happened to be behind
    /// the workout cover, and there is no discard path from the summary.
    private func finishPostWorkoutSummary() {
        if active.finishedSummary?.session != nil {
            try? context.save()
        }
        active.finishedSummary = nil
        selection = .home
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        if RatingPrompt.workoutFinished(version: version) {
            Task {
                // After the summary has slid away, on Home.
                try? await Task.sleep(for: .seconds(1))
                requestReview()
            }
        }
    }

    var body: some View {
        @Bindable var active = active
        return ZStack {
            nativeTabs

            // Warm-up lives above the tabs and below the workout cover. When
            // the phase ends, the session cover slides over it and only then
            // is it dismissed, so Home never flashes in between.
            if warmupCover.isPresented {
                WarmupPhaseCover(controller: warmupCover)
                    .transition(.identity)
                    .zIndex(30)
            }

            // Explicit Watch action results use one non-layout-affecting host.
            // The observer lives in a leaf so Watch handshake updates never
            // invalidate the root tab shell or its mounted tab bodies.
            WatchSyncToastHost()
                .zIndex(20)

        }
        .environment(\.rootTabSelection, $selection)
        .environment(warmupCover)
        .environment(weekSurface)
        .sheet(item: $weekSurface.surface) { surface in
            // A sheet is a fresh presentation root. Re-inject the root-scoped
            // environment explicitly: HomeView reads WarmupCoverController and
            // WeekSurfacePresenter during dynamic-property updates even on the
            // week surfaces, and a missing Observable environment traps with
            // EXC_BREAKPOINT while the sheet is being presented.
            WeekSurfaceView(surface: surface)
                .environment(model)
                .environment(settings)
                .environment(active)
                .environment(contributions)
                .environment(warmupCover)
                .environment(weekSurface)
                .environment(\.rootTabSelection, $selection)
                .environment(\.modelContext, context)
                .environment(\.cadenceModelContainer, context.container)
        }
        // The live workout + its finish summary share ONE root-level cover
        // (launch-blockers Phase 1b). A cover — not a NavigationStack push — so
        // lock/unlock can never pop the session (iOS 17 NavigationStack drops
        // non-Codable path values on background). Ending a workout swaps the
        // surface identity `.session` → `.summary` in place: no Home flash.
        .fullScreenCover(item: $active.presentedSurface) { surface in
            switch surface {
            case .session(let session):
                AdaptiveSessionRoot(session: session)
            case .summary(let finished):
                // Tapping an exercise expands it read-only in place (field test
                // 2026-08-18 #1, decision D7). Editing what was just logged stays
                // reachable through the toolbar's Edit, which reopens the session
                // — the escape hatch NFR-8 requires.
                let reviewSession = finished.session
                WorkoutSummaryView(data: finished.data,
                                   onEdit: reviewSession.map { session in
                                       {
                                           active.finishedSummary = nil
                                           active.presentedSurface = .session(session)
                                       }
                                   },
                                   onDone: finishPostWorkoutSummary)
            }
        }
        // Keep the screen awake while a workout is active in any navigation
        // state — presented or minimized — except a paused-and-minimized one
        // (e.g. crash-recovered onto Home), which shouldn't burn the screen.
        .keepAwake(active.isActive && !(active.isPaused && active.presentedSurface == nil))
        .onReceive(heartbeatTimer) { _ in
            // Bounded foreground backstop; reconciling is not activity. Do no
            // work at all when no workout is live so the 5s pulse never wakes
            // the cardio coordinator or Live Activity while idle.
            if active.isActive {
                reconcileStrengthInactivity()
                active.writeHeartbeat()
            }
            if model.phoneCardio.session != nil {
                reconcilePhoneCardio()
            }
            if let request = CadencePlatformRequestStore.consumeLiveActivityRequest() {
                NotificationCenter.default.post(name: .cadenceLiveActivityActionRequested,
                                                object: request)
            }
            if active.isActive {
                WorkoutLiveActivityCoordinator.shared.update(
                    elapsedSeconds: Int(active.clock.elapsed()),
                    status: active.isPaused ? String(localized: "Paused") : String(localized: "Active"),
                    isPaused: active.isPaused,
                    restEndsAt: active.restEndsAt,
                    nextExercise: active.nextExercise,
                    nextSetSummary: active.nextSetSummary,
                    nextSetToken: active.nextSetToken)
            } else if model.phoneCardio.session != nil {
                // A live phone cardio session keeps (and refreshes) its own.
                model.syncPhoneCardioLiveActivity()
            }
            // Idle launch/scene/active-boundary paths already reconcile any
            // orphaned Live Activity. Do not touch ActivityKit from this 5 s
            // pulse while idle: `Activity.activities` is synchronous system IPC.
        }
        .onChange(of: selection) { _, tab in
            mountedTabs.insert(tab)
        }
        .onChange(of: active.isActive) { _, isActive in
            // Workout start/end boundary: propagate summary state (bounded by the tracker).
            model.pushSettingsContext(reason: .workoutBoundary)
            if isActive, let session = active.strengthSession {
                WorkoutLiveActivityCoordinator.shared.start(
                    title: session.title.isEmpty ? String(localized: "Workout") : session.title,
                    restEndsAt: active.restEndsAt,
                    nextExercise: active.nextExercise,
                    nextSetSummary: active.nextSetSummary,
                    nextSetToken: active.nextSetToken)
            } else if !PhoneCardioLiveActivityContent.isLive(model.phoneCardio.session) {
                WorkoutLiveActivityCoordinator.shared.end()
            }
        }
        .task {
            // Crash/upgrade recovery FIRST (launch-blockers Phase 1e): re-adopt
            // an in-progress workout paused and return straight to its session
            // surface. A workout is never auto-ended or discarded, no matter
            // how stale. Manual minimization remains a deliberate path to Home.
            installStrengthFinalizer()
            recoverActiveSessionIfNeeded()
            model.attachPendingWatchRoutes()
            model.findInterruptedCardio()
            // End any Live Activity orphaned by a previous launch when no
            // workout is running (issue #74).
            if !PhoneCardioLiveActivityContent.isLive(model.phoneCardio.session) {
                WorkoutLiveActivityCoordinator.shared.reconcile(workoutIsActive: active.isActive)
            }
            // Recovery can make the workout active before this view's
            // `.onChange` observer is installed. Reconcile once after launch
            // so a recovered workout always gets its Live Activity.
            if active.isActive, let session = active.strengthSession {
                WorkoutLiveActivityCoordinator.shared.start(
                    title: session.title.isEmpty ? String(localized: "Workout") : session.title,
                    restEndsAt: active.restEndsAt,
                    nextExercise: active.nextExercise,
                    nextSetSummary: active.nextSetSummary,
                    nextSetToken: active.nextSetToken)
            } else if PhoneCardioLiveActivityContent.isLive(model.phoneCardio.session) {
                // Recovered phone cardio session re-adopts its Live Activity.
                model.syncPhoneCardioLiveActivity()
            } else {
                // Launch cleanup: end any activity orphaned by a prior process.
                WorkoutLiveActivityCoordinator.shared.reconcile(
                    workoutIsActive: active.isActive, hasStrengthSession: active.strengthSession != nil)
            }
            // The training log is local-only for App Store submission, so there
            // is no cloud restore or upload step here. Export/import remains the
            // portable backup path.
        }
        .onChange(of: scenePhase) { _, phase in
            // Reconcile BEFORE anything else: foregrounding is never activity, and an
            // expired workout ends at its original deadline, not at wake-up time.
            if phase == .active { reconcileStrengthInactivity(); reconcilePhoneCardio() }
            // Leaving the foreground is the last safe main-actor turn before
            // suspension; commit any buffered strength HR samples once instead
            // of relying on a per-batch SwiftData save during the workout.
            if phase != .active, active.isActive {
                active.heartRateRecorder?.flush()
            }
            active.writeHeartbeat()
            // End any Live Activity that outlived its workout (e.g. a finish
            // while suspended could lose the async end) on every transition.
            if !active.isActive {
                WorkoutLiveActivityCoordinator.shared.reconcile(
                    workoutIsActive: false, hasStrengthSession: false,
                    hasPhoneCardioSession: PhoneCardioLiveActivityContent.isLive(model.phoneCardio.session))
            }
            guard phase == .active else { return }
            model.pushSettingsContext(reason: .activation)
            if let request = CadencePlatformRequestStore.consumeLiveActivityRequest() {
                NotificationCenter.default.post(name: .cadenceLiveActivityActionRequested,
                                                object: request)
            }
        }
        .alert("Workout ended automatically", isPresented: Binding(
            get: { model.autoEndedCardio != nil && !model.phoneCardioHasLiveView },
            set: { if !$0 { model.dismissAutoEndedNotice() } })) {
            Button("OK", role: .cancel) { model.dismissAutoEndedNotice() }
        } message: {
            Text("Your cardio workout was paused for inactivity and not resumed, so it was saved at the automatic end time. Paused time is not counted. You can find it in History.")
        }
        .modifier(InterruptedCardioAlert(model: model))
        .alert("Workout ended", isPresented: Binding(
            get: { active.inactivityNotice != nil },
            set: { if !$0 { active.inactivityNotice = nil } })) {
            Button("OK", role: .cancel) { active.inactivityNotice = nil }
        } message: {
            Text(inactivityNoticeMessage)
        }
        .modifier(WatchSettingsContextSync(settings: settings, model: model))
        .onReceive(NotificationCenter.default.publisher(for: .cadenceShowThisWeek)) { _ in
            selection = .strength
        }
        .activityFileImport(activityFiles)
        .onOpenURL { url in
            // A FIT, GPX, TCX or zip file opened from Garmin Connect, Files or Mail.
            if url.isFileURL { return activityFiles.open(url) }
            guard url.scheme == "cladiron" else { return }
            if url.host == "this-week" || url.path == "/this-week" {
                // Preserve existing deep links while taking people to the
                // first of the two dedicated weekly surfaces.
                selection = .strength
            } else if url.host == "workout" || url.path == "/workout" {
                selection = .home
                CadencePlatformRequestStore.requestStartWorkout()
                NotificationCenter.default.post(name: .cadenceStartTodaysWorkout, object: nil)
            } else {
                // Old weekly-plan deep links remain safe after the Plan tab is
                // retired: one-off scheduled workouts are reached from Home.
                selection = .home
            }
        }
        .onContinueUserActivity(CadenceHandoff.planActivityType) { _ in
            selection = .home
        }
    }

    @ViewBuilder
    private var nativeTabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $selection) {
                SwiftUI.Tab("Today", systemImage: "figure.strengthtraining.traditional", value: .home) { HomeView() }
                SwiftUI.Tab("Calendar", systemImage: "calendar", value: .calendar) {
                    if mountedTabs.contains(.calendar) { CalendarView() } else { Color.clear }
                }
                SwiftUI.Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: .progress) {
                    if mountedTabs.contains(.progress) { AdaptiveProgressRoot() } else { Color.clear }
                }
                SwiftUI.Tab("Find", systemImage: "magnifyingglass", value: .search, role: .search) {
                    if mountedTabs.contains(.search) { FindExercisesView() } else { Color.clear }
                }
            }
            .modifier(MinimizeTabBarOnScrollDown())
            .modifier(LiveWorkoutTabAccessory(active: active))
        } else {
            TabView(selection: $selection) {
                HomeView().tabItem { Label("Today", systemImage: "figure.strengthtraining.traditional") }.tag(Tab.home)
                Group {
                    if mountedTabs.contains(.calendar) { CalendarView() } else { Color.clear }
                }
                .tabItem { Label("Calendar", systemImage: "calendar") }.tag(Tab.calendar)
                Group {
                    if mountedTabs.contains(.progress) { AdaptiveProgressRoot() } else { Color.clear }
                }
                .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }.tag(Tab.progress)
                Group {
                    if mountedTabs.contains(.search) { FindExercisesView() } else { Color.clear }
                }
                .tabItem { Label("Find", systemImage: "magnifyingglass") }.tag(Tab.search)
            }
        }
    }

    /// Re-adopts an in-progress session after a crash, force-quit, jetsam, or
    /// app upgrade (launch-blockers Phase 1e). The session is adopted PAUSED
    /// (`.auto`), immediately presented, and the dead gap is excluded from the
    /// clock via the heartbeat.
    private func recoverActiveSessionIfNeeded() {
        guard active.strengthSession == nil else { return }
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate {
                $0.endedAt == nil && $0.deletedAt == nil && !$0.isLogged
            },
            sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
        guard let candidate = ActiveSessionRecovery.candidate(in: sessions) else {
            WorkoutHeartbeatStore.clear()
            return
        }
        active.adopt(candidate, heartbeat: WorkoutHeartbeatStore.read())
        // Reconcile before re-presenting: an expired session is finalized at its deadline.
        reconcileStrengthInactivity()
        if active.isActive { active.present() }
    }

    private var inactivityNoticeMessage: String {
        guard let notice = active.inactivityNotice else { return "" }
        return String(localized: "\(notice.message). Your logged sets were saved in History; the workout was not resumed.")
    }

    /// Reconciles a parked/backgrounded phone cardio session at its original deadline.
    private func reconcilePhoneCardio() {
        model.phoneCardioSettings = settings
        Task { await model.reconcilePhoneCardio() }
    }

    /// Ends an expired phone strength session without needing `SessionView`.
    private func reconcileStrengthInactivity() {
        guard active.reconcileStrengthInactivity(enabled: settings.autoEndOnIdle,
                                                 timeoutMinutes: settings.idleTimeoutMinutes) != nil else { return }
        try? context.save()
    }

    /// App-owned side effects for finalization; runs exactly once per ended session.
    private func installStrengthFinalizer() {
        active.strengthFinalizer = { [model, active, context, settings] session, reason in
            guard reason == .inactivity else { return }
            let recorder = active.heartRateRecorder
            recorder?.flush()
            model.stopWatchWorkout(forPhoneSessionID: session.id)
            if let scheduledID = session.scheduledWorkoutID,
               !session.orderedSets.isEmpty,
               let scheduled = try? context.fetch(FetchDescriptor<ScheduledWorkout>(
                   predicate: #Predicate { $0.id == scheduledID })).first {
                _ = try? ScheduledWorkoutStore.markCompleted(
                    recordID: scheduled.id,
                    in: context,
                    sessionID: session.id,
                    occurrenceDate: session.date,
                    occurrenceDayKey: session.scheduledOccurrenceDayKey)
            }
            let sessionID = session.id
            Task { @MainActor in
                if let recorder, !recorder.snapshot.isEmpty {
                    let profile = await cardioIntensityProfile(model: model, settings: settings)
                    active.finalizeHeartRate(profile: profile, sessionID: sessionID)
                }
            }
        }
    }

}

/// Leaf observer/host for transient Watch-sync action results. Keeping the
/// `watchSyncState` observation here means Watch handshake acknowledgements do
/// not re-evaluate `RootTabView` and every mounted tab with it.
private struct WatchSyncToastHost: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var watchSyncToast: WatchSyncToast?

    var body: some View {
        Group {
            if watchSyncToast != nil {
                GeometryReader { proxy in
                    VStack(spacing: 8) {
                        if let watchSyncToast {
                            WatchSyncToastView(toast: watchSyncToast)
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.top, proxy.safeAreaInsets.top + 52)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
        }
        .onChange(of: model.watchSyncState) { _, state in
            showWatchSyncToast(for: state)
        }
    }

    private func showWatchSyncToast(for state: WatchSyncState) {
        // A successful confirmation is ambient status, not an event: the Watch
        // heartbeat re-confirms repeatedly, and toasting every time made the
        // screen flash "Watch confirmed" every few seconds.
        if case .upToDate = state { return }
        guard let text = state.toastText else { return }
        let toast = WatchSyncToast(text: text, isFailure: state.isFailure)
        withAnimation(reduceMotion ? nil : CadenceMotion.emphasis) {
            watchSyncToast = toast
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            guard watchSyncToast?.id == toast.id else { return }
            withAnimation(reduceMotion ? nil : CadenceMotion.emphasis) {
                watchSyncToast = nil
            }
        }
    }
}

private struct MinimizeTabBarOnScrollDown: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

private struct LiveWorkoutTabAccessory: ViewModifier {
    let active: ActiveWorkoutModel

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            let enabled = active.isActive && active.strengthSession != nil
            content.tabViewBottomAccessory(isEnabled: enabled) {
                if let session = active.strengthSession, enabled { accessory(session) }
            }
        } else {
            content.tabViewBottomAccessory {
                if active.isActive, let session = active.strengthSession { accessory(session) }
            }
        }
    }

    private func accessory(_ session: WorkoutSession) -> some View {
        Button { active.present() } label: {
            HStack(spacing: 10) {
                Image(systemName: "figure.strengthtraining.traditional")
                Text(session.title.isEmpty ? String(localized: "Workout in progress") : session.title)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up")
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tab.liveWorkoutAccessory")
    }
}

/// Pushes the Watch-facing settings context whenever one of its inputs changes.
/// Split out of `RootTabView.body` so the modifier chain stays type-checkable.
private struct WatchSettingsContextSync: ViewModifier {
    let settings: AppSettings
    let model: AppModel

    func body(content: Content) -> some View {
        content
            .onChange(of: settings.unit) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.distanceUnit) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.intervalColorBlind) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.restSeconds) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.warmupMinutes) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.cooldownMinutes) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.workoutSounds) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.spokenCues) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.showStrengthEffort) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.lastIntervalProtocolID) { _, _ in model.pushSettingsContext() }
            // Inputs of the Watch single-exercise Suggest context.
            .onChange(of: settings.trainingGoal) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.experienceLevel) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.preferredWorkoutStyle) { _, _ in model.pushSettingsContext() }
            .onChange(of: settings.coachSchedulePreferences) { _, _ in model.pushSettingsContext() }
    }
}

private struct WatchSyncToast: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let isFailure: Bool
}

private struct WatchSyncToastView: View {
    let toast: WatchSyncToast

    var body: some View {
        Label(toast.text, systemImage: toast.isFailure ? "exclamationmark.triangle.fill" : "applewatch")
            .cadenceFont(.captionSemibold)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .overlay {
                Capsule()
                    .stroke(toast.isFailure ? Color.red.opacity(0.45) : Color.green.opacity(0.35), lineWidth: 1)
            }
            .padding(.horizontal, 16)
            .accessibilityIdentifier("watchSync.toast")
    }
}
