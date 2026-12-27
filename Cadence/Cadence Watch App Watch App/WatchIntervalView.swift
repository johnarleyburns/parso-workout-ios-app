import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 058–060 — timed interval runner. Swipe between
/// Controls, the phase face, and Heart; work/rest faces show the coloured
/// headline, countdown, pulse, phase bar and the next phase.
struct WatchIntervalView: View {
    let plan: IntervalPlan
    let kind: String
    let type: CardioType
    let spec: WorkoutConfigurationSpec?
    let scheduledOccurrence: WatchScheduledOccurrenceProvenance?
    let onDone: () -> Void

    @State private var runner: IntervalRunner
    @State private var haptics: WatchIntervalHaptics
    @State private var isShowingConfirmEnd = false
    @State private var isShowingDetails = false
    @State private var showSummary = false
    @State private var page: Page = .main

    enum Page: Hashable { case controls, main, map, heart }

    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchAppSettings
    @Environment(\.scenePhase) private var scenePhase

    private var pageIndex: Int {
        pages.firstIndex(of: page) ?? 0
    }

    private var usesGPS: Bool { spec?.usesGPS == true }
    private var pages: [Page] { usesGPS ? [.controls, .main, .map, .heart] : [.controls, .main, .heart] }

    init(plan: IntervalPlan, kind: String, type: CardioType? = nil,
         spec: WorkoutConfigurationSpec? = nil,
         scheduledOccurrence: WatchScheduledOccurrenceProvenance? = nil,
         initialPhaseSkips: Int = 0,
         onDone: @escaping () -> Void = {}) {
        self.plan = plan
        self.kind = kind
        self.type = type ?? (kind.localizedCaseInsensitiveContains("boxing") ? .boxing : .hiit)
        self.spec = spec
        self.scheduledOccurrence = scheduledOccurrence
        self.onDone = onDone
        let initialRunner = IntervalRunner(plan: plan)
        for _ in 0..<max(0, initialPhaseSkips) { initialRunner.skipPhase() }
        _runner = State(initialValue: initialRunner)
        _haptics = State(initialValue: WatchIntervalHaptics())
    }

    var body: some View {
        NavigationStack {
            Group {
                if showSummary {
                    WatchIntervalSummaryView(plan: plan, type: type, onDone: onDone)
                } else {
                    pager
                        .task {
                            while !Task.isCancelled {
                                advance(to: Date())
                                try? await Task.sleep(for: .milliseconds(500))
                            }
                        }
                        .alert("End Workout?", isPresented: $isShowingConfirmEnd) {
                            Button("End", role: .destructive) { endWorkout() }
                            Button("Cancel", role: .cancel) {}
                        }
                }
            }
        }
        .onAppear {
            watchManager.resetSavedSummary()
            watchManager.beginCardioWorkout(type: type.rawValue,
                                            cardioType: type,
                                            spec: spec ?? WorkoutConfigurationSpec(for: type.rawValue),
                                            trackInactivity: false,
                                            scheduledOccurrence: scheduledOccurrence)
            watchManager.startHeartRatePolling()
            WatchTripleCue.play(soundsEnabled: watchAppSettings.workoutSounds,
                                spokenCuesEnabled: watchAppSettings.spokenCues)
            WatchWorkoutVoiceCoach.shared.speak(
                .workoutStarted(title: kind), enabled: watchAppSettings.spokenCues)
            WatchWorkoutVoiceCoach.shared.prepare([.paused, .resumed], enabled: watchAppSettings.spokenCues)
        }
        .onDisappear {
            if scenePhase != .background {
                watchManager.finishCardioSession(save: false)
            }
            haptics.stop()
        }
        .ownsWatchWorkoutSession()
    }

    private var pager: some View {
        TabView(selection: $page) {
            WatchIntervalControlsPage(
                runner: runner,
                onPause: togglePause,
                onEnd: { isShowingConfirmEnd = true },
                onSkip: { skipPhase(); page = .main },
                onDetails: { isShowingDetails = true })
                .tag(Page.controls)
            intervalPage.tag(Page.main)
            if usesGPS { WatchRoutePage(isShowing: page == .map).tag(Page.map) }
            WatchHeartPage(isShowing: page == .heart).tag(Page.heart)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .sheet(isPresented: $isShowingDetails) { WatchIntervalDetailsView(plan: plan, runner: runner) }
        .watchPageIndex(current: pageIndex, count: pages.count)
        .environment(\.watchPagePosition, WatchPagePosition(current: pageIndex, count: pages.count))
    }

    private var intervalPage: some View {
        Group {
            if runner.phaseKind == .warmup || runner.phaseKind == .cooldown {
                WatchIntervalPhaseTimerFace(runner: runner)
            } else {
                WatchIntervalWorkRestFace(plan: plan, kind: kind, spec: spec, runner: runner)
            }
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func advance(to date: Date) {
        runner.now = date
        guard !runner.isPaused else { return }
        haptics.tick(runner: runner,
                     soundsEnabled: watchAppSettings.workoutSounds,
                     spokenEnabled: watchAppSettings.spokenCues,
                     isBoxing: isBoxingInterval,
                     currentRound: plan.currentWorkRound(atElapsed: runner.elapsed))
        if runner.isComplete, !showSummary {
            transitionToSummary()
        }
    }

    private func togglePause() {
        if runner.isPaused {
            runner.resume()
            WatchWorkoutVoiceCoach.shared.speak(.resumed, enabled: watchAppSettings.spokenCues)
        } else {
            runner.pause()
            WatchWorkoutVoiceCoach.shared.speak(.paused, enabled: watchAppSettings.spokenCues)
        }
    }

    private func skipPhase() {
        runner.skipPhase()
        if runner.isComplete { transitionToSummary() }
    }

    private func endWorkout() {
        runner.end()
        transitionToSummary()
    }

    private func transitionToSummary() {
        guard !showSummary else { return }
        WatchTripleCue.play(soundsEnabled: watchAppSettings.workoutSounds,
                            spokenCuesEnabled: watchAppSettings.spokenCues)
        WatchWorkoutVoiceCoach.shared.speak(.workoutComplete,
                                            enabled: watchAppSettings.spokenCues)
        let sum = watchManager.liveSummary()
        watchManager.savedSummary = WatchWorkoutManager.SavedWorkoutSummary(
            duration: sum.duration,
            avgHR: sum.avgHR,
            maxHR: sum.maxHR,
            distanceMeters: sum.distanceMeters,
            hrSamples: watchManager.currentHRSamplesForSummary
        )
        showSummary = true
    }

    private var isBoxingInterval: Bool {
        type == .boxing || kind.localizedCaseInsensitiveContains("boxing")
            || plan.name.localizedCaseInsensitiveContains("boxing")
    }
}
