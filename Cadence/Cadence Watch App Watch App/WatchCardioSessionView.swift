import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchCardioSessionView: View {
    let kind: WorkoutConfigurationSpec.CardioKind
    let spec: WorkoutConfigurationSpec
    var race: WatchRaceLegActions?
    let onDone: () -> Void

    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings

    @Environment(\.scenePhase) private var scenePhase

    @State private var metrics: CardioMetricsModel?
    @State private var pendingSummary: WatchWorkoutManager.SavedWorkoutSummary?
    @State private var isShowingConfirmEnd = false
    @State private var startFailure = false
    @State private var isPreparing = true
    @State private var legSaved = false
    @State private var page: Page = .metrics

    enum Page: Hashable { case controls, metrics, map, heart }

    private var pageIndex: Int {
        pages.firstIndex(of: page) ?? 0
    }

    /// The map comes right after the numbers, for anything GPS records.
    private var pages: [Page] {
        spec.usesGPS ? [.controls, .metrics, .map, .heart] : [.controls, .metrics, .heart]
    }

    var body: some View {
        NavigationStack {
            Group {
                if let summary = pendingSummary, let metrics {
                    WatchCardioSummaryView(
                        summary: summary,
                        metrics: metrics,
                        lapText: lapSummaryText,
                        isSwim: kind == .swim,
                        onDone: save
                    )
                } else if isPreparing {
                    WatchCardioStartingView(
                        sport: kindTitle,
                        mode: spec.trainingMode == .intervals
                            ? String(localized: "Intervals")
                            : String(localized: "Steady state"))
                } else if let metrics {
                    activePages(metrics)
                } else {
                    ProgressView()
                }
            }
        }
        .task {
            if metrics == nil {
                metrics = makeMetrics()
            }
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            isPreparing = false
        }
        .onAppear {
            watchManager.reconcileCardioInactivity()
            if metrics == nil {
                metrics = makeMetrics()
                WatchTripleCue.play(soundsEnabled: watchSettings.workoutSounds,
                                    spokenCuesEnabled: watchSettings.spokenCues)
                WatchWorkoutVoiceCoach.shared.speak(
                    .workoutStarted(title: String(describing: kind)), enabled: watchSettings.spokenCues)
                WatchWorkoutVoiceCoach.shared.prepare([.paused, .resumed], enabled: watchSettings.spokenCues)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { watchManager.reconcileCardioInactivity() } // not activity
            guard phase == .active, kind == .swim, pendingSummary == nil else { return }
            page = .metrics
            watchManager.enablePendingSwimWaterLock()
            if let metrics { update(metrics) }
        }
        .onChange(of: watchManager.cardioInactivityNotice) { _, notice in
            // The policy already saved and queued this workout; leave the live screen.
            if notice != nil, pendingSummary == nil { onDone() }
        }
        .onChange(of: watchManager.workoutStartError, initial: true) { _, error in
            if kind == .swim, error != nil { startFailure = true }
        }
        .alert("Swim could not start", isPresented: $startFailure) {
            Button("OK") { onDone() }
        } message: { Text(watchManager.workoutStartError ?? "Please try starting the swim again.") }
        .onDisappear {
            WatchWorkoutVoiceCoach.shared.stop()
            if case nil = pendingSummary, !legSaved {
                watchManager.finishCardioSession(save: false)
            }
        }
        .ownsWatchWorkoutSession()
    }

    private func activePages(_ metrics: CardioMetricsModel) -> some View {
        // The pager is deliberately NOT wrapped in TimelineView: that rebuilt
        // every page (and its list) once a second while the user was scrolling.
        // The metrics model updates itself below; only its readers invalidate.
        TabView(selection: $page) {
            WatchCardioControlsView(
                isSwim: kind == .swim,
                isPaused: watchManager.isPaused,
                automaticallyTracksLaps: spec.poolLengthMeters != nil,
                onEnd: { isShowingConfirmEnd = true },
                onPause: {
                    watchManager.togglePause()
                    WatchWorkoutVoiceCoach.shared.speak(
                        watchManager.isPaused ? .paused : .resumed,
                        enabled: watchSettings.spokenCues)
                    update(metrics)
                },
                onLock: { watchManager.enableWaterLock() },
                onLap: { watchManager.incrementManualLap(); update(metrics) }
            )
            .tag(Page.controls)
            WatchCardioView(metrics: metrics, kind: kind, spec: spec, isShowing: page == .metrics)
                .tag(Page.metrics)
            if spec.usesGPS {
                WatchRoutePage(isShowing: page == .map)
                    .tag(Page.map)
            }
            WatchHeartPage(isShowing: page == .heart)
                .tag(Page.heart)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .safeAreaInset(edge: .bottom) {
            if let race, !watchManager.cardioAutoPaused {
                Button { saveLeg(race, ending: false) } label: {
                    if let next = race.next {
                        Label("Next: \(next.displayName)", systemImage: next.raceSymbol)
                    } else {
                        Label("Finish race", systemImage: "flag.checkered")
                    }
                }
                .buttonStyle(WatchPillStyle(kind: .primary, small: true))
                .accessibilityIdentifier("watch.race.next")
            }
            if watchManager.cardioAutoPaused {
                VStack(spacing: 4) {
                    Text("Paused automatically because no activity was detected. It will end and save if not resumed.")
                        .watchCaption().multilineTextAlignment(.center)
                    Button("Resume") {
                        watchManager.resumeCardioFromBanner()
                        WatchWorkoutVoiceCoach.shared.speak(.resumed, enabled: watchSettings.spokenCues)
                        update(metrics)
                    }
                    .accessibilityIdentifier("watch.cardio.autoPaused.resume")
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("watch.cardio.autoPaused")
            }
        }
        .watchPageIndex(current: pageIndex, count: pages.count)
        .environment(\.watchPagePosition, WatchPagePosition(current: pageIndex, count: pages.count))
        .alert("End Workout?", isPresented: $isShowingConfirmEnd) {
            Button("End", role: .destructive) {
                if let race { saveLeg(race, ending: true) } else { prepareSummary() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .onAppear { update(metrics) }
        .task {
            while !Task.isCancelled {
                update(metrics)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func update(_ metrics: CardioMetricsModel) {
        #if DEBUG
        let isCatalog = WatchScreenshotSupport.isCatalogAutoLaunch
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-CadenceWatchScreenshotRoute") { page = .map }
        if isCatalog || arguments.contains("-CadenceWatchScreenshotCardio")
            || arguments.contains("-CadenceWatchScreenshotRoute") {
            metrics.elapsed = 754
            metrics.hrBPM = 142
            metrics.hrZone = 3
            metrics.lapCount = 3
            metrics.manualLapCount = 3
            metrics.lapStartElapsed = 720
            metrics.previousLapSeconds = 240
            if spec.usesGPS {
                metrics.distanceMeters = 2140
                metrics.elevationText = ElevationChange(gain: 18, loss: 12).text(unit: metrics.distanceUnit)
                metrics.currentPaceSecPerKm = 352
                metrics.currentSpeedMPS = 2.84
            }
            metrics.setAutoPaused(false)
            return
        }
        #endif
        let live = watchManager.liveSummary()
        metrics.updateElapsed(live.duration)
        metrics.updateHR(watchManager.currentBPM)
        metrics.updateDistance(live.distanceMeters)
        watchManager.updateSplits()
        metrics.splitText = watchManager.route.splitText()
        metrics.sensorText = watchManager.route.sensorText
        // Kept once known: the summary shows it after the route is handed over.
        metrics.elevationText = watchManager.route.elevation()?.text(unit: metrics.distanceUnit) ?? metrics.elevationText
        metrics.lapCount = watchManager.autoLapCount
        metrics.manualLapCount = watchManager.manualLapCount
        metrics.trackLapCount(kind == .swim ? metrics.lapCount : metrics.manualLapCount)
        metrics.setAutoPaused(watchManager.isPaused)
    }

    private func makeMetrics() -> CardioMetricsModel {
        CardioMetricsModel(kind: kind, unit: watchSettings.unit, distanceUnit: watchSettings.distanceUnit,
                           heartRateEnabled: spec.heartRateEnabled, gpsEnabled: spec.usesGPS,
                           poolLengthMeters: spec.poolLengthMeters)
    }

    /// A race goes straight on: the leg is saved without a summary to close.
    private func saveLeg(_ race: WatchRaceLegActions, ending: Bool) {
        guard !legSaved else { return }
        legSaved = true
        WatchHaptics.tap()
        race.save(currentSummary())
        if ending { race.end() }
    }

    private func currentSummary() -> WatchWorkoutManager.SavedWorkoutSummary {
        if let metrics { update(metrics) }
        let live = watchManager.liveSummary()
        return WatchWorkoutManager.SavedWorkoutSummary(
            duration: live.duration, avgHR: live.avgHR, maxHR: live.maxHR,
            distanceMeters: live.distanceMeters, hrSamples: watchManager.currentHRSamplesForSummary)
    }

    private func prepareSummary() {
        isShowingConfirmEnd = false
        WatchTripleCue.play(soundsEnabled: watchSettings.workoutSounds,
                            spokenCuesEnabled: watchSettings.spokenCues)
        WatchWorkoutVoiceCoach.shared.speak(
            .workoutComplete, enabled: watchSettings.spokenCues)
        pendingSummary = currentSummary()
    }

    private func save() {
        if let summary = pendingSummary {
            watchManager.enqueueCardioCompletion(type: cardioType, summary: summary)
        }
        watchManager.finishCardioSession(save: true)
        onDone()
    }

    private var cardioType: CardioType {
        switch kind {
        case .run: return .run
        case .walk: return .walk
        case .cycle: return .cycle
        case .swim: return .swim
        case .hiit: return .hiit
        case .boxing: return .boxing
        case .rowing: return .rowing
        case .elliptical: return .elliptical
        case .stairClimber: return .stairClimber
        case .dance: return .dance
        case .other: return .other
        case .strength: return .other
        }
    }

    private var kindTitle: String {
        let type = cardioType
        guard spec.usesGPS else { return type.displayName }
        return spec.location == .outdoor ? String(localized: "Outdoor \(type.displayName)")
                                         : type.displayName
    }

    private var lapSummaryText: String? {
        guard spec.poolLengthMeters != nil else { return nil }
        return "\(metrics?.lapCount ?? 0)"
    }
}
