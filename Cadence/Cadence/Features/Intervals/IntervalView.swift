import SwiftUI
import Combine
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The flagship interval screen (field-testing §06): the WHOLE screen is the
/// signal — bright green during work, yellow in the last 30 s, flashing in the
/// last 3 s, red during rest — readable from across the room for low-vision use.
/// Meaning is always also carried by a large label + icon (never colour alone).
struct IntervalView: View {
    let plan: IntervalPlan
    let saveType: CardioType
    var captureHR = false
    var estimatedIntensity: EstimatedCardioIntensity? = nil
    var showsCoachSays = true
    /// Notifies the presenter (Home) the instant a workout is persisted, so its
    /// history-derived surfaces refresh without waiting for app re-entry.
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings
    @Environment(\.rootTabSelection) private var rootTabSelection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var runner: IntervalRunner
    @State private var cues = IntervalCues()
    @State private var cueScheduler: IntervalCueScheduler?
    @State private var flashOn = false
    @State private var finished = false
    @State private var finishedSummary: WorkoutSummaryData?
    @State private var hrSamples: [HRSamplePoint] = []
    @State private var lastHRSecond = -1
    @State private var showSkipConfirmation = false
    /// 3…1 pre-start countdown before the workout clock begins; nil once running.
    @State private var preStartSecond: Int? = 3
    @State private var preStartTask: Task<Void, Never>?
    private let tick = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    init(plan: IntervalPlan, saveType: CardioType, captureHR: Bool = false,
         estimatedIntensity: EstimatedCardioIntensity? = nil,
         showsCoachSays: Bool = true,
         onSaved: @escaping (CardioWorkout) -> Void = { _ in }) {
        self.plan = plan
        self.saveType = saveType
        self.captureHR = captureHR
        self.estimatedIntensity = estimatedIntensity
        self.showsCoachSays = showsCoachSays
        self.onSaved = onSaved
        _runner = State(initialValue: IntervalRunner(plan: plan))
    }

    private var state: FullScreenColorState { runner.colorState }
    private var isImminent: Bool { state == .imminent }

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
                    Text("Get Ready").font(.title.weight(.heavy))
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
            runner.restart()
            let scheduler = IntervalCueScheduler(runner: runner, cues: cues)
            cueScheduler = scheduler
            scheduler.start()
        }
    }

    /// Reopening a minimized (paused) workout restores the exact runner and HR
    /// samples; the pre-start countdown is skipped and no second session starts.
    private func adoptParked() -> Bool {
        guard preStartTask == nil, let parked = model.parkedCardio.session,
              parked.route == .interval, let parkedRunner = parked.intervalRunner else { return false }
        _ = model.parkedCardio.take()
        runner = parkedRunner
        hrSamples = parked.hrSamples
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
            route: .interval, type: saveType, captureHR: captureHR,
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
        ZStack {
            background.ignoresSafeArea()

            VStack(spacing: 16) {
                // The chosen protocol's name stays visible the whole workout.
                HStack {
                    WallClockLabel()
                    Spacer()
                }
                .padding(.horizontal)
                planNamePill
                    .padding(.top, 8)
                    .accessibilityIdentifier("interval.planName")
                if showsCoachSays {
                    CoachSaysView(context: liveCoachSays, tint: .white)
                        .padding(.horizontal)
                }
                Spacer()
                Image(systemName: icon).scaledSystemFont(64, relativeTo: .largeTitle, weight: .bold)
                Text(label.uppercased())
                    .scaledSystemFont(40, relativeTo: .largeTitle, weight: .heavy, design: .rounded)
                    .lineLimit(2).multilineTextAlignment(.center)
                    .accessibilityIdentifier("interval.phaseLabel")
                Text(Format.duration(runner.phaseRemaining))
                    .scaledSystemFont(120, relativeTo: .largeTitle, weight: .black, design: .rounded)
                    .monospacedDigit().fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("interval.countdown")
                Text("Total left \(Format.duration(runner.overallRemaining))")
                    .font(.headline).opacity(0.85)
                WatchAwareLiveHRBigView(bpm: model.hrm.currentBPM, zone: liveZone, avgHR: liveAvgHR,
                              idPrefix: "interval", label: String(localized: "Interval heart rate"))
                Spacer()

                // Skip the current phase (warm-up/work/rest/cool-down) — feedback
                // batch 5. Big hit target above the Pause/End pair.
                HStack(spacing: 16) {
                    Button(action: { showSkipConfirmation = true }) {
                        Label("Skip", systemImage: "forward.fill")
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .cadenceGlassButton(tint: .black.opacity(0.4))
                    .accessibilityIdentifier("interval.skip")
                    .accessibilityLabel("Skip phase")

                    if runner.phaseKind == .warmup || runner.phaseKind == .cooldown {
                        Button {
                            runner.addTime(60)
                        } label: {
                            Label("1 min", systemImage: "plus")
                                .frame(maxWidth: .infinity, minHeight: 56)
                        }
                        .cadenceGlassButton(tint: .black.opacity(0.4))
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
                .padding(.bottom, runner.isPaused ? 0 : nil)
                if runner.isPaused {
                    ReturnToTodayButton(idPrefix: "interval") { dismiss() }
                        .padding(.bottom)
                }
            }
            .foregroundStyle(.white)
            .padding()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(runner.phaseRemaining)) seconds left")
        .statusBarHidden()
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
            cueScheduler?.stop()
            cues.deactivate()
        }
    }

    // MARK: Colour palette (label + icon also convey meaning, NFR-2)

    @ViewBuilder
    private var planNamePill: some View {
        let pill = Text(plan.name.uppercased())
            .font(.title3.weight(.heavy))
            .padding(.horizontal, 14).padding(.vertical, 6)
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            pill.glassEffect(.regular, in: Capsule())
        } else {
            pill.background(.black.opacity(0.25), in: Capsule())
        }
    }

    private var background: Color {
        // Color-blind-safe palette swaps green/red for blue/purple (decision #20);
        // meaning is also carried by the label + icon, never colour alone.
        let cb = settings.intervalColorBlind
        switch state {
        case .work: return cb ? .blue : .green
        case .warning: return .yellow
        case .imminent: return (reduceMotion ? .yellow : (flashOn ? .yellow : .orange))
        case .rest: return cb ? .purple : .red
        case .neutral: return cb ? .gray : .blue
        }
    }
    private var icon: String {
        switch state {
        case .work, .warning, .imminent: return "bolt.fill"
        case .rest: return "pause.circle.fill"
        case .neutral: return "figure.cooldown"
        }
    }
    private var label: String { runner.phaseLabel.isEmpty ? String(localized: "Get Ready") : runner.phaseLabel }

    // MARK: Loop

    private func advance() {
        runner.now = Date()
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
        runner.isPaused ? runner.resume() : runner.pause()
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

    private func finish(elapsedOverride: TimeInterval? = nil) async {
        guard !finished else { return }
        finished = true
        runner.end()
        cues.completed()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        model.stopWatchWorkout()
        let start = runner.clock.startedAt
        let end = Date()
        // Capture the protocol structure (rounds, work/rest, warm-up/cool-down, and
        // how many work rounds were actually finished) so history shows the detail
        // (feedback batch 4 / roadmap P5). Warm-up/cool-down reflect *actual* time
        // consumed (feedback batch 6).
        let interval = IntervalSummary.from(plan: plan, elapsed: elapsedOverride ?? runner.elapsed)
        // Real HR captured from the strap during the workout (feedback batch 5).
        let hr = HRSampling.downsample(hrSamples)
        let bpms = hr.map(\.bpm).filter { $0 > 0 }
        let avgHR = bpms.isEmpty ? nil : bpms.reduce(0, +) / Double(bpms.count)
        var summary = CardioWorkoutSummary(id: UUID(), type: saveType, start: start, end: end,
                                           distanceMeters: nil,
                                           activeEnergyKcal: CardioMath.estimateCalories(
                                               type: saveType, seconds: end.timeIntervalSince(start), avgHR: avgHR),
                                           hrSamples: hr, route: [],
                                           intervalSummary: interval)
        let profile = await cardioIntensityProfile(model: model, settings: settings)
        summary.intensityProfile = profile
        summary.intensitySummary = CardioMinuteAccumulator.summarize(
            duration: end.timeIntervalSince(start), samples: hr, profile: profile)
        summary.applyEstimatedIntensity(estimatedIntensity)
        summary.metEstimate = METEstimator.cardio(type: saveType, duration: end.timeIntervalSince(start))
        let saved = try? WorkoutRepository.saveRecordedCardio(summary, source: .iphone,
                                                              healthKitWorkoutUUID: nil, in: context)
        if let saved {
            let report = await model.healthBackup.enqueueAndDrain(cardio: saved)
            if let hkID = report.savedObjectIDs[saved.id] {
                saved.healthKitWorkoutUUID = hkID
                try? context.save()
            }
            onSaved(saved)
            finishedSummary = WorkoutSummaryData.from(cardio: saved)
        } else {
            dismiss()
        }
    }
}
