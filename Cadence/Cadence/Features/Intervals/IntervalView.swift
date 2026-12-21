import SwiftUI
import Combine
import MapKit
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The flagship interval screen (field-testing §06): the WHOLE screen is the
/// signal — bright green during work, yellow in the last 30 s, flashing in the
/// last 3 s, red during rest — readable from across the room for low-vision use.
/// Meaning is always also carried by a large label + icon (never colour alone).
///
/// Intervals are a mode under every cardio type: `saveType` records the chosen
/// modality, and `usesGPS` adds the live route map plus distance/pace while the
/// same interval runner, cues and audio run underneath.
struct IntervalView: View {
    let plan: IntervalPlan
    let saveType: CardioType
    var captureHR = false
    var usesGPS = false
    var goalMeters: Double?
    var customTitle: String?
    var estimatedIntensity: EstimatedCardioIntensity? = nil
    var showsCoachSays = true
    /// Notifies the presenter (Home) the instant a workout is persisted, so its
    /// history-derived surfaces refresh without waiting for app re-entry.
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @Environment(\.rootTabSelection) var rootTabSelection
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    @State var runner: IntervalRunner
    @State var cues = IntervalCues()
    @State private var cueScheduler: IntervalCueScheduler?
    @State var finished = false
    @State var finishedSummary: WorkoutSummaryData?
    @State var hrTracker = IntervalHRTracker()
    @State private var showSkipConfirmation = false
    @State private var showEndConfirmation = false
    @State private var showingCoach = false
    @State private var showingRoute = false
    /// GPS/HR recorder for the chosen cardio modality. Started with the interval
    /// clock so a run/walk/cycle/row interval also saves its route and distance.
    @State var recorder: CardioRecorder?
    /// 3…1 pre-start countdown before the workout clock begins; nil once running.
    @State private var preStartSecond: Int? = 3
    @State private var preStartTask: Task<Void, Never>?
    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    init(plan: IntervalPlan, saveType: CardioType, captureHR: Bool = false,
         usesGPS: Bool = false, goalMeters: Double? = nil, customTitle: String? = nil,
         recorder: CardioRecorder? = nil,
         estimatedIntensity: EstimatedCardioIntensity? = nil,
         showsCoachSays: Bool = true,
         onSaved: @escaping (CardioWorkout) -> Void = { _ in }) {
        self.plan = plan
        self.saveType = saveType
        self.captureHR = captureHR
        self.usesGPS = usesGPS
        self.goalMeters = goalMeters
        self.customTitle = customTitle
        self.estimatedIntensity = estimatedIntensity
        self.showsCoachSays = showsCoachSays
        self.onSaved = onSaved
        _runner = State(initialValue: IntervalRunner(plan: plan))
        _recorder = State(initialValue: recorder)
    }

    var body: some View {
        if let finishedSummary {
            WorkoutSummaryView(data: finishedSummary, onDone: {
                rootTabSelection.wrappedValue = .home
                dismiss()
            })
        } else {
            runnerView
                .keepAwake()
                .overlay { IntervalCountdownOverlay(runner: runner, preStartSecond: preStartSecond) }
                .onAppear { if !adoptParked() { beginPreStart() } }
                .onDisappear { preStartTask?.cancel() }
        }
    }

    /// Counts 3-2-1 (visually, with tick + optional spoken "Get ready") before the
    /// workout clock starts, then starts the runner and cue scheduler.
    private func beginPreStart() {
        guard preStartTask == nil else { return }
        cues.spokenEnabled = settings.spokenCues
        cues.isBoxing = saveType == .boxing
        cues.celebrationStyle = settings.celebrationStyle
        preStartTask = Task { @MainActor in
            for second in stride(from: 3, through: 1, by: -1) {
                preStartSecond = second
                cues.getReady(second: second)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
            }
            preStartSecond = nil
            startRecorderIfNeeded()
            runner.restart()
            let scheduler = IntervalCueScheduler(runner: runner, cues: cues)
            cueScheduler = scheduler
            scheduler.start()
        }
    }

    /// Starts the modality recorder at the same moment as the interval clock.
    /// GPS intervals therefore save the same route/distance as steady cardio.
    private func startRecorderIfNeeded() {
        guard recorder == nil else { return }
        if usesGPS {
            model.location.setHighAccuracy(settings.gpsHighAccuracy)
            model.location.requestAuthorization()
        }
        let r = CardioRecorder(location: model.location, hrm: model.hrm)
        r.start(type: saveType, usesGPS: usesGPS)
        recorder = r
    }

    /// Reopening a minimized (paused) workout restores the exact runner and HR
    /// samples; the pre-start countdown is skipped and no second session starts.
    private func adoptParked() -> Bool {
        guard preStartTask == nil, let parked = model.parkedCardio.session,
              parked.route == .interval, let parkedRunner = parked.intervalRunner else { return false }
        _ = model.parkedCardio.take()
        runner = parkedRunner
        hrTracker.replace(parked.hrSamples, lastSecond: Int(parkedRunner.elapsed))
        recorder = parked.recorder
        cues.spokenEnabled = settings.spokenCues
        cues.isBoxing = saveType == .boxing
        cues.celebrationStyle = settings.celebrationStyle
        preStartSecond = nil
        preStartTask = Task {} // marks the pre-start as already consumed
        let scheduler = IntervalCueScheduler(runner: runner, cues: cues)
        cueScheduler = scheduler
        scheduler.start()
        return true
    }

    /// Dismissal while paused minimizes; End routes through `finish`, which
    /// sets `finished` first, so this never parks an ended workout.
    private func parkIfMinimized() {
        guard runner.isPaused, !finished, !runner.isComplete else { return }
        model.parkedCardio.park(ParkedCardioSession(
            route: .interval, type: saveType, recorder: recorder, captureHR: captureHR,
            intervalRunner: runner, intervalPlan: plan, hrSamples: hrTracker.samples))
    }

    private var runnerView: some View {
        ZStack {
            IntervalPhaseBackground(runner: runner,
                                    colorBlind: settings.intervalColorBlind,
                                    reduceMotion: reduceMotion)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CardioLiveTopBar(onDismiss: {
                        if runner.isPaused { dismiss() }
                    }, canDismiss: runner.isPaused) {
                        IntervalAddMinuteButton(runner: runner)
                        Button("Skip phase") { showSkipConfirmation = true }
                            .accessibilityIdentifier("interval.skip")
                        if showsCoachSays {
                            Button("Coach says") { showingCoach = true }
                                .accessibilityIdentifier("interval.menu.coach")
                        }
                        if usesGPS {
                            Button("Route") { showingRoute = true }
                                .accessibilityIdentifier("interval.menu.route")
                        }
                        Button("End workout", role: .destructive) {
                            showEndConfirmation = true
                        }
                        .accessibilityIdentifier("interval.menu.end")
                    }
                    IntervalProgressReadout(plan: plan, runner: runner)
                    IntervalPhaseReadout(runner: runner)
                    IntervalRoundReadout(plan: plan, runner: runner)
                    HStack(alignment: .top, spacing: 16) {
                        IntervalHRReadout(tracker: hrTracker)
                        IntervalNextPhaseReadout(plan: plan, runner: runner)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CadenceBottomBar {
                    CardioLiveActionBar(
                        isPaused: runner.isPaused,
                        onPauseToggle: togglePause,
                        onEnd: { Task { await finish() } },
                        onMinimize: { dismiss() },
                        idPrefix: "interval",
                        pauseTint: CadenceTheme.time)
                }
            }
            IntervalPhaseChangeObserver(runner: runner, onChange: handlePhaseChange)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(plan.name)
        .statusBarHidden()
        .interactiveDismissDisabled(!runner.isPaused)
        .confirmationDialog("Skip this phase?", isPresented: $showSkipConfirmation, titleVisibility: .visible) {
            Button("Skip", role: .destructive, action: skipPhase)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will advance to the next phase.")
        }
        .confirmationDialog("End workout?", isPresented: $showEndConfirmation,
                            titleVisibility: .visible) {
            Button("End workout", role: .destructive) { Task { await finish() } }
                .accessibilityIdentifier("workout.endConfirm")
            Button("Keep going", role: .cancel) {}
                .accessibilityIdentifier("workout.endCancel")
        }
        .sheet(isPresented: $showingCoach) {
            CardioInfoSheet(title: "Coach says") {
                IntervalCoachSaysHost(plan: plan, runner: runner)
            }
        }
        .sheet(isPresented: $showingRoute) {
            CardioInfoSheet(title: "Route") {
                IntervalRouteReadout(location: model.location, recorder: recorder)
                    .frame(minHeight: 280)
            }
        }
        .onAppear {
            cues.spokenEnabled = settings.spokenCues
            cues.isBoxing = saveType == .boxing
            cues.celebrationStyle = settings.celebrationStyle
        }
        .onReceive(tick) { _ in advance() }
        .onChange(of: runner.isPaused) { _, paused in announceCardioPaused(paused) }
        .onDisappear {
            parkIfMinimized()
            if !finished, model.parkedCardio.session == nil { _ = recorder?.end() }
            cueScheduler?.stop()
            cues.deactivate()
        }
    }

    // MARK: Loop

    private func advance() {
        runner.now = Date()
        recorder?.tick()
        // Sample the strap's HR once per whole elapsed second (feedback batch 5).
        if !runner.isPaused {
            let whole = Int(runner.elapsed)
            if let bpm = model.hrm.currentBPM {
                hrTracker.append(bpm: bpm, atSecond: whole)
            }
        }
        // The last-3s flash is rendered inside IntervalPhaseBackground from
        // the timeline clock; no parent state/redraw is needed for it.
        // Cue scheduling (30 s warning, countdown ticks) is handled by
        // IntervalCueScheduler so it fires reliably in the background.

        if runner.isComplete && !finished { Task { await finish() } }
    }

    private func handlePhaseChange() {
        if let kind = runner.phaseKind { cues.phaseChanged(to: kind, label: runner.phaseLabel) }
        cueScheduler?.resetForNewPhase()
    }

    private func togglePause() {
        if runner.isPaused {
            runner.resume()
            recorder?.resume()
        } else {
            runner.pause()
            recorder?.pause()
        }
    }

    /// Skips the active phase and re-arms the cue trackers for the new phase. When
    /// the skip ends the workout (skipping the final phase), finish with the
    /// *pre-skip* elapsed so the cut-short phase records its actual time, not the
    /// skipped-to-end length (feedback batch 6).
    private func skipPhase() {
        let preSkipElapsed = runner.elapsed
        runner.skipPhase()
        cueScheduler?.resetForNewPhase()
        if runner.isComplete && !finished { Task { await finish(elapsedOverride: preSkipElapsed) } }
    }
}

/// Live interval Coach says. Keeps the dynamic runner observation inside a leaf
/// so the root interval view and ScrollView shell are not invalidated each tick.
private struct IntervalCoachSaysHost: View {
    let plan: IntervalPlan
    let runner: IntervalRunner

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            CoachSaysView(context: Self.context(plan: plan, runner: runner),
                          tint: Self.ink(runner))
        }
    }

    private static func context(plan: IntervalPlan, runner: IntervalRunner) -> CoachSaysContext {
        let round = plan.currentWorkRound(atElapsed: runner.elapsed)
        return CoachSaysContexts.cardio(
            title: plan.name,
            elapsed: runner.elapsed,
            round: round,
            totalRounds: plan.workRounds,
            phase: runner.phaseLabel,
            phaseRemaining: runner.phaseRemaining,
            overallRemaining: runner.overallRemaining,
            refreshKey: "\(round)-\(runner.phaseKind.map(String.init(describing:)) ?? "")")
    }

    private static func ink(_ runner: IntervalRunner) -> Color {
        switch runner.colorState {
        case .work, .warning, .imminent: return .black
        case .rest, .neutral: return .white
        }
    }
}

private struct IntervalRouteReadout: View {
    let location: LocationTracker
    let recorder: CardioRecorder?

    var body: some View {
        IntervalRoutePanel(
            coordinates: location.fixes.map {
                CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
            },
            distanceMeters: recorder?.distanceMeters ?? 0,
            paceSecPerKm: recorder.flatMap {
                CardioMath.paceSecPerKm(distanceMeters: $0.distanceMeters,
                                        seconds: TimeInterval($0.elapsed))
            })
    }
}
