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
    @State var flashOn = false
    @State var finished = false
    @State var finishedSummary: WorkoutSummaryData?
    @State var hrSamples: [HRSamplePoint] = []
    @State private var lastHRSecond = -1
    @State private var showSkipConfirmation = false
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

    var state: FullScreenColorState { runner.colorState }
    var isImminent: Bool { state == .imminent }
    private var stateInk: Color {
        switch state {
        case .work, .warning, .imminent: return .black
        case .rest, .neutral: return .white
        }
    }

    /// Live HR zone from the strap/watch BPM, using the same default HRmax the
    /// cardio recorder uses (190) so the interval readout matches the other
    /// cardio surfaces.
    private var liveZone: Int {
        guard let bpm = model.hrm.currentBPM, bpm > 0 else { return 0 }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: nil))
    }

    /// Running average of this session's sampled HR (the same numbers saved on
    /// finish, pre-downsample).
    private var liveAvgHR: Double? {
        let v = hrSamples.map(\.bpm).filter { $0 > 0 }
        return v.isEmpty ? nil : v.reduce(0, +) / Double(v.count)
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
                .overlay { countdownOverlay }
                .onAppear { if !adoptParked() { beginPreStart() } }
                .onDisappear { preStartTask?.cancel() }
        }
    }

    /// The digit shown for the pre-start or pre-interval "get ready" countdown.
    private var countdownDigit: Int? { preStartSecond ?? runner.startCountdownSecond }

    @ViewBuilder
    private var countdownOverlay: some View {
        if let digit = countdownDigit {
            ZStack {
                Color.black.opacity(0.75).ignoresSafeArea()
                VStack(spacing: 12) {
                    Text("Get Ready").fontWeight(.semibold)
                    Text("\(digit)")
                        .scaledSystemFont(200, relativeTo: .largeTitle, weight: .black, design: .rounded)
                        .monospacedDigit()
                        .accessibilityIdentifier("interval.getReadyDigit")
                }
                .foregroundStyle(.white)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Get ready, \(digit)")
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
        hrSamples = parked.hrSamples
        recorder = parked.recorder
        lastHRSecond = Int(parkedRunner.elapsed)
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
            intervalRunner: runner, intervalPlan: plan, hrSamples: hrSamples))
    }

    private var liveCoachSays: CoachSaysContext {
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

    private var runnerView: some View {
        let round = plan.currentWorkRound(atElapsed: runner.elapsed)
        let progress = plan.totalDuration > 0
            ? min(1, max(0, runner.elapsed / plan.totalDuration)) : 0
        return ZStack {
            background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .center, spacing: 16) {
                    HStack {
                        WallClockLabel()
                        Spacer()
                    }
                    planNamePill
                        .accessibilityIdentifier("interval.planName")
                    if showsCoachSays {
                        CoachSaysView(context: liveCoachSays, tint: stateInk)
                    }
                    Image(systemName: icon).scaledSystemFont(64, relativeTo: .largeTitle, weight: .bold)
                    Text(label.uppercased())
                        .cadenceFont(.title)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("interval.phaseLabel")
                    CadenceMetricText(text: Format.duration(runner.phaseRemaining))
                        .contentTransition(.numericText())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("interval.countdown")
                    VStack(spacing: 4) {
                        Text("Round \(round)/\(plan.workRounds)")
                        Text("Total left \(Format.duration(runner.overallRemaining))")
                    }
                    .cadenceFont(.bodySemibold)
                    .opacity(0.9)
                    ProgressView(value: progress)
                        .tint(stateInk)
                    WatchAwareLiveHRBigView(bpm: model.hrm.currentBPM, zone: liveZone, avgHR: liveAvgHR,
                                  idPrefix: "interval", label: String(localized: "Interval heart rate"))
                    if usesGPS {
                        IntervalRoutePanel(
                            coordinates: model.location.fixes.map {
                                CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
                            },
                            distanceMeters: recorder?.distanceMeters ?? 0,
                            paceSecPerKm: recorder.flatMap {
                                CardioMath.paceSecPerKm(distanceMeters: $0.distanceMeters,
                                                        seconds: TimeInterval($0.elapsed))
                            })
                        .frame(maxHeight: 170)
                        .accessibilityIdentifier("interval.routePanel")
                    }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.vertical, CadenceTheme.pageTopInset)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: CadenceTheme.bottomBarGap) {
                    HStack(spacing: 16) {
                        Button(action: { showSkipConfirmation = true }) {
                            Label("Skip", systemImage: "forward.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadenceSecondaryButtonStyle())
                        .accessibilityIdentifier("interval.skip")
                        .accessibilityLabel("Skip phase")

                        if runner.phaseKind == .warmup || runner.phaseKind == .cooldown {
                            Button {
                                runner.addTime(60)
                            } label: {
                                Label("1 min", systemImage: "plus")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(CadenceSecondaryButtonStyle())
                            .accessibilityIdentifier("interval.addMinute")
                            .accessibilityLabel("Add one minute")
                        }
                    }
                    WorkoutControlBar(
                        isPaused: runner.isPaused,
                        onPauseToggle: togglePause,
                        onEnd: { Task { await finish() } },
                        idPrefix: "interval",
                        endTint: .black.opacity(0.4),
                        pauseTint: .black.opacity(0.4)
                    )
                    if runner.isPaused {
                        ReturnToTodayButton(idPrefix: "interval") { dismiss() }
                    }
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.vertical, CadenceTheme.bottomBarVerticalPadding)
                .background(Color.black.opacity(0.22))
            }
        }
        .foregroundStyle(stateInk)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(runner.phaseRemaining)) seconds left")
        .statusBarHidden()
        .interactiveDismissDisabled(!runner.isPaused)
        .confirmationDialog("Skip this phase?", isPresented: $showSkipConfirmation, titleVisibility: .visible) {
            Button("Skip", role: .destructive, action: skipPhase)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will advance to the next phase.")
        }
        .onAppear {
            cues.spokenEnabled = settings.spokenCues
            cues.isBoxing = saveType == .boxing
            cues.celebrationStyle = settings.celebrationStyle
        }
        .onReceive(tick) { _ in advance() }
        .onChange(of: runner.currentPhaseID) { _, _ in
            if let kind = runner.phaseKind { cues.phaseChanged(to: kind, label: runner.phaseLabel) }
            cueScheduler?.resetForNewPhase()
        }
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
            if whole != lastHRSecond, let bpm = model.hrm.currentBPM, bpm > 0 {
                hrSamples.append(HRSamplePoint(t: TimeInterval(whole), bpm: bpm))
                lastHRSecond = whole
            }
        }
        // Flash toggle for the last-3s imminent state (honours Reduce Motion).
        if isImminent && !reduceMotion {
            withAnimation(.easeInOut(duration: 0.25)) { flashOn.toggle() }
        } else { flashOn = false }
        // Cue scheduling (30 s warning, countdown ticks) is handled by
        // IntervalCueScheduler so it fires reliably in the background.

        if runner.isComplete && !finished { Task { await finish() } }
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
