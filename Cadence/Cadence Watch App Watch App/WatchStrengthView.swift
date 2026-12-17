import SwiftUI
import SwiftData
import WidgetKit
import WatchConnectivity
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
/// Watch redesign §5 P1–P4 — the workout pager: Controls ◂ Set Card ▸ Plan ▸ Heart.
/// It always returns to the Set Card. Finish starts cool-down, then the summary.
struct WatchStrengthView: View {
    @State private var flowModel: WatchStrengthFlowModel?
    @State private var shouldStopWorkoutOnDisappear = false
    @State private var page: Page = .main
    @State private var moment: Moment?

    enum Page: Hashable { case controls, main, plan, heart }
    enum Moment: Equatable { case logged(String), personalRecord(String) }

    private let resumingSession: WorkoutSession?
    private let title: String
    private let plannedExerciseNames: [String]
    private let repLadder: [Int]
    private let planKey: String?
    private let planPayload: WatchPlanPayload?
    private let initialPartnerNames: [String]
    private let startingPerformerName: String?
    private let restSecondsOverride: Int?
    private let skipsWarmup: Bool
    private let plannedDurationSeconds: TimeInterval?
    private let scheduledWorkoutID: UUID?
    private let occurrenceDayKey: String?

    init(resuming session: WorkoutSession? = nil,
         title: String = "Strength",
         plannedExerciseNames: [String] = [],
         repLadder: [Int] = [],
         planKey: String? = nil,
         planPayload: WatchPlanPayload? = nil,
         initialPartnerNames: [String] = [],
         startingPerformerName: String? = nil,
         restSeconds: Int? = nil,
         skipsWarmup: Bool = false,
         plannedDurationSeconds: TimeInterval? = nil,
         scheduledWorkoutID: UUID? = nil,
         occurrenceDayKey: String? = nil) {
        self.resumingSession = session
        self.title = title
        self.plannedExerciseNames = plannedExerciseNames
        self.repLadder = repLadder
        self.planKey = planKey
        self.planPayload = planPayload
        self.initialPartnerNames = initialPartnerNames
        self.startingPerformerName = startingPerformerName
        self.restSecondsOverride = restSeconds
        self.skipsWarmup = skipsWarmup
        self.plannedDurationSeconds = plannedDurationSeconds
        self.scheduledWorkoutID = scheduledWorkoutID
        self.occurrenceDayKey = occurrenceDayKey
    }

    @Environment(\.modelContext) private var modelContext
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    /// Every completion/discard/auto-end path lands on Home, at any push
    /// depth; see WatchHomeResetSignal.swift.
    @Environment(\.watchReturnToHome) private var returnToHome

    var body: some View {
        Group {
            if let model = flowModel {
                content(model)
            } else {
                ProgressView("Loading...")
            }
        }
        .task { await startIfNeeded() }
        .onDisappear {
            WatchWorkoutVoiceCoach.shared.stop()
            if shouldStopWorkoutOnDisappear, watchManager.isActive {
                watchManager.stopWorkout(save: false)
                CadenceWatchWidgetStore.clear()
            }
        }
        .onChange(of: flowModel?.stage) { old, newStage in
            guard let newStage else { return }
            switch newStage {
            case .discarded:
                if let payload = flowModel?.discardPayload { WatchSyncSender.send(payload) }
                shouldStopWorkoutOnDisappear = true
                watchManager.stopWorkout(save: false)
                watchManager.resetFinalizedStrengthCapture()
                returnToHome()
            case .summary:
                // A zero-cooldown finish reaches here directly. Capture before
                // stopWorkout clears hrRecorder/sessionStart. Idempotent for
                // cooldown paths which already captured the same snapshot.
                // Cooldown paths already completed (completion ID minted); only a direct
                // zero-cooldown finish still needs the shared completion here.
                if let model = flowModel, model.session?.completionID == nil {
                    watchManager.completeStrengthWorkout(model: model)
                }
                // The workout is over; stop recording now rather than when Done is tapped, which
                // the user may never do (field test 2026-10-03: a session ran for 27 hours).
                if watchManager.isActive, watchManager.phoneRequestID == nil {
                    watchManager.stopWorkout(save: false)
                }
            case .home where { if case .warmup = old { return true } else { return false } }():
                // Warm-up finished or skipped → straight into the first planned set.
                if let model = flowModel { startFirstPlannedSet(model) }
            case .home:
                // Last set of an exercise (or nothing planned yet) → the Plan page.
                if old != .home { page = .plan }
            case .keypad, .rest, .addExercise, .partners, .warmup:
                page = .main
            default:
                break
            }
        }
        .onChange(of: flowModel?.setCount) { _, _ in
            watchManager.recordStrengthMeaningfulActivity(.setMutation)
        }
        .onChange(of: flowModel?.exerciseCount) { _, _ in
            watchManager.recordStrengthMeaningfulActivity(.structuralEdit)
        }
        .onChange(of: flowModel?.partners.count) { _, _ in
            watchManager.recordStrengthMeaningfulActivity(.structuralEdit)
        }
        .onChange(of: watchManager.strengthInactivityEndedSessionID) { _, id in
            // Auto-end finished the session underneath this screen; leave without re-stopping.
            guard id != nil, id == flowModel?.session?.id || flowModel?.session == nil else { return }
            playCompletionCue()
            shouldStopWorkoutOnDisappear = false
            returnToHome()
        }
        .onChange(of: flowModel?.lastLoggedSetID) { _, id in
            guard id != nil, let model = flowModel else { return }
            showMoment(model)
        }
        .navigationBarBackButtonHidden(true)
        .ownsWatchWorkoutSession()
    }

    /// Finish goes straight to the cool-down; the completion cue plays once at
    /// the actual end (zero-cooldown summary, End Workout, or cool-down finish).
    private func finishWorkout() {
        watchManager.recordStrengthMeaningfulActivity(.userPause) // explicit finish
        flowModel?.finish()
        if case .summary = flowModel?.stage { playCompletionCue() }
    }

    /// "End Workout" skips the cool-down and goes straight to the Saved summary.
    private func endWorkoutNow() {
        watchManager.recordStrengthMeaningfulActivity(.userPause)
        guard let model = flowModel else { return }
        model.finish()
        // A workout with no logged sets is discarded by `finish()`; only skip
        // the cool-down when there is an actual session to summarize.
        if case .cooldown = model.stage {
            model.skipCooldown()
        }
        if case .summary = model.stage { playCompletionCue() }
    }

    /// Speech and bells are mutually exclusive: when spoken cues are enabled
    /// the voice is the cue; otherwise the wrist gets three taps and one
    /// three-bell sound.
    private func playCompletionCue() {
        WatchTripleCue.play(soundsEnabled: watchSettings.workoutSounds,
                            spokenCuesEnabled: watchSettings.spokenCues)
        WatchWorkoutVoiceCoach.shared.speak(.workoutComplete,
                                            enabled: watchSettings.spokenCues)
    }

    @ViewBuilder
    private func content(_ model: WatchStrengthFlowModel) -> some View {
        switch model.stage {
        case .warmup:
            WatchWarmUpView(model: model)
        case .cooldown:
            WatchCoolDownView(model: model)
        case .summary:
            WatchStrengthSummaryView(model: model, onDismiss: {
                shouldStopWorkoutOnDisappear = true
                if watchManager.isActive { watchManager.stopWorkout(save: false) }
                returnToHome()
            })
        case .discarded, .idle:
            EmptyView()
        default:
            pager(model)
        }
    }

    private var pageIndex: Int {
        switch page {
        case .controls: 0
        case .main: 1
        case .plan: 2
        case .heart: 3
        }
    }

    private func pager(_ model: WatchStrengthFlowModel) -> some View {
        TabView(selection: $page) {
            WatchStrengthControlsPage(model: model, onFinish: { finishWorkout() },
                                      onEndNow: { endWorkoutNow() },
                                      onShowSets: { page = .plan },
                                      plannedDurationSeconds: plannedDurationSeconds)
            .tag(Page.controls)

            ZStack {
                mainPage(model)
                if let moment { momentView(moment) }
            }
            .tag(Page.main)

            WatchStrengthHomeView(model: model, onSelect: { page = .main }, isVisible: page == .plan)
                .tag(Page.plan)

            WatchHeartPage()
                .tag(Page.heart)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .watchPageIndex(current: pageIndex, count: 4)
        .environment(\.watchPagePosition, WatchPagePosition(current: pageIndex, count: 4))
        // One stable header per page; no per-page toolbar-height jump.
        .toolbar(.hidden, for: .navigationBar)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert("Workout complete", isPresented: Binding(
            get: { model.allExercisesCompletePrompt },
            set: { model.allExercisesCompletePrompt = $0 }
        )) {
            Button("Add exercise") {
                model.restTimer.skip()
                model.goToAddExercise(mode: .find)
            }
            Button("Dismiss", role: .cancel) {}
        } message: {
            Text("Add another exercise or finish and save your workout.")
        }
    }

    @ViewBuilder
    private func mainPage(_ model: WatchStrengthFlowModel) -> some View {
        switch model.stage {
        case .keypad:
            WatchSetKeypadView(model: model)
        case .rest:
            WatchRestView(model: model)
        case .addExercise:
            WatchAddExerciseView(model: model, mode: model.addExerciseMode)
        case .partners:
            WatchPartnersView(model: model)
        default:
            WatchAddExerciseView(model: model, mode: model.addExerciseMode)
        }
    }

    // MARK: Moments (M1/M2)

    private func showMoment(_ model: WatchStrengthFlowModel) {
        // Logging immediately advances the flow into rest. Use the immutable logged
        // context, not the next-set/current-card exercise.
        let name = model.lastLoggedSetContext?.exerciseName ?? model.currentExerciseName ?? ""
        let next: Moment = model.lastLoggedSetWasPR ? .personalRecord(name) : .logged(name)
        if case .personalRecord = next { WKInterfaceDevice.current().play(.notification) }
        withAnimation(.easeOut(duration: 0.2)) { moment = next }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(model.lastLoggedSetWasPR ? 2 : 1.1))
            withAnimation { moment = nil }
        }
    }

    @ViewBuilder
    private func momentView(_ moment: Moment) -> some View {
        // Saved feedback (Cladiron Watch v4 screens 018 / 028 / 036): confirm
        // the saved load and reps before the rest view appears.
        let context = flowModel?.lastLoggedSetContext
        let exerciseName = context?.exerciseName.localizedExerciseName
            ?? flowModel?.currentExerciseName?.localizedExerciseName ?? ""
        let resultText: String = {
            guard let context, let model = flowModel else { return "" }
            return "\(Format.weight(context.weightKg, unit: model.unit)) × \(context.reps)"
        }()
        let isPR: Bool = {
            if case .personalRecord = moment { return true }
            return false
        }()
        let footer: (String, Color) = {
            if isPR { return ("New record", WatchTone.accent) }
            guard let model = flowModel, model.performerOptions.count > 1 else {
                let seconds = max(60, model?.restTimer.remaining ?? 60)
                return ("Rest · \(WatchStrengthPreviewDefaults.restText(seconds))", WatchTone.accent)
            }
            return ("\(model.currentPerformerName) is next", WatchTone.cardio)
        }()
        VStack(spacing: 8) {
            Image(systemName: "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(WatchTone.accent)
            Text(exerciseName)
                .font(WatchType.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(resultText)
                .font(WatchType.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(footer.0)
                .font(WatchType.bodyBold)
                .foregroundStyle(footer.1)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { self.moment = nil }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(isPR ? "watchStrength.prMoment" : "watchStrength.savedFeedback")
    }

    // MARK: Start

    /// Reads the bounded recent-history slice on a background context; this
    /// used to fault the last 20 sessions and build their rep ladders on the
    /// main actor before the workout screen could appear.
    private func recentDefaultRepScheme() async -> [Int]? {
        guard !WatchScreenshotSupport.isScreenshotLaunch else { return nil }
        let container = modelContext.container
        let resumingID = resumingSession?.id
        return await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            guard let recent = try? WorkoutRepository.recentSessions(bg, limit: 20) else { return nil }
            return WorkoutRepScheme.lastUsed(in: recent, excluding: resumingID)
        }.value
    }

    private func startFirstPlannedSet(_ m: WatchStrengthFlowModel) {
        if let first = m.exerciseList.first?.exercise, resumingSession == nil, !plannedExerciseNames.isEmpty {
            m.startLogSet(for: first)
            page = .main
        }
    }

    private func startIfNeeded() async {
        guard flowModel == nil else { return }
        // The Custom start screen's rest choice lives only in this view's init, so a
        // resumed session (relaunch) would otherwise fall back to the global default.
        let activeRestKey = "watch.strength.activeRestSeconds"
        let defaults = UserDefaults.standard
        if let override = restSecondsOverride {
            defaults.set(override, forKey: activeRestKey)
        } else if resumingSession == nil {
            defaults.removeObject(forKey: activeRestKey)
        }
        let storedRest = resumingSession != nil ? defaults.object(forKey: activeRestKey) as? Int : nil
        let defaultScheme = await recentDefaultRepScheme() ?? WorkoutRepScheme.fallback
        guard flowModel == nil, !Task.isCancelled else { return }
        let m = WatchStrengthFlowModel(
            context: modelContext,
            unit: watchSettings.unit,
            cooldownDefault: watchSettings.cooldownMinutes,
            restDefault: restSecondsOverride ?? storedRest ?? watchSettings.restSeconds,
            warmupDefault: watchSettings.warmupMinutes,
            setDefaultHistory: PersistedWatchSetDefaultHistory(),
            defaultRepScheme: defaultScheme
        )
        m.prRule = watchSettings.prRule
        m.prFormula = watchSettings.formula
        m.start(
            resuming: resumingSession,
            title: title,
            plannedExerciseNames: plannedExerciseNames,
            repLadder: repLadder,
            planKey: planKey,
            planPayload: planPayload,
            initialPartnerNames: initialPartnerNames,
            createSession: true,
            scheduledWorkoutID: scheduledWorkoutID,
            occurrenceDayKey: occurrenceDayKey
        )
        if resumingSession == nil, let startingPerformerName {
            _ = m.startWithPerformer(named: startingPerformerName)
        }
        flowModel = m
        watchManager.strengthModelContainer = modelContext.container
        if !WatchScreenshotSupport.isScreenshotLaunch, let id = m.session?.id {
            watchManager.beginStrengthInactivityTracking(sessionID: id, explicitResume: resumingSession != nil)
        }
        page = m.exerciseList.isEmpty ? .plan : .main
        if resumingSession == nil, !skipsWarmup, m.beginWarmup() {
            page = .main
        } else {
            startFirstPlannedSet(m)
        }
        WatchScreenshotSupport.prepareRestScreenshotIfNeeded(m)
        if WatchScreenshotSupport.wantsRestScreenshot { watchManager.currentBPM = 132 }
        CadenceWatchWidgetStore.save(CadenceWatchWidgetState(workoutTitle: title))
        WidgetCenter.shared.reloadTimelines(ofKind: "CadenceWatchSmartStackWidget")
        if !WatchScreenshotSupport.isScreenshotLaunch {
            if watchManager.isActive {
                if watchManager.isPaused { watchManager.recordStrengthMeaningfulActivity(.userResume); watchManager.userToggleStrengthPause(origin: .userControl) }
            } else {
                watchManager.startWorkout(type: "strength")
            }
        }
        // Resuming after relaunch is not a workout start; only a fresh start cues.
        // Play after the workout session exists. Screenshot launches skip audio
        // so a hosted Watch simulator never waits on audio activation.
        if resumingSession == nil, !WatchScreenshotSupport.isScreenshotLaunch {
            WatchTripleCue.play(soundsEnabled: watchSettings.workoutSounds,
                                spokenCuesEnabled: watchSettings.spokenCues)
            WatchWorkoutVoiceCoach.shared.speak(.workoutStarted(title: title), enabled: watchSettings.spokenCues)
        }
    }
}
