import SwiftUI
import Combine
import MapKit
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Purpose-built outdoor GPS screen for Run / Walk / Cycle (field-testing §05)
/// restyled for the redesign (SPEC §4.8 `CardioLive`/`CardioPaused`).
struct OutdoorCardioView: View {
    let type: CardioType
    var customTitle: String? = nil
    var goalMeters: Double? = nil
    var captureHR = false
    var estimatedIntensity: EstimatedCardioIntensity? = nil
    var warmupMinutes: Int = 0
    var cooldownMinutes: Int = 0
    /// False only in the screenshot catalog, which shows the live screen.
    var countsDown = true
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @Environment(\.rootTabSelection) var rootTabSelection

    @State var recorder: CardioRecorder?
    @State var clock = WorkoutClock()
    @State var finishedSummary: WorkoutSummaryData?
    @State var cancelled = false
    @State var phoneSessionID: UUID?
    @State private var didConfigureStart = false
    @State var showCountdown = false
    @State var showWarmup = false
    @State var showCooldown = false
    @State var cooldownDone = false

    var body: some View {
        Group {
            if let finishedSummary {
                WorkoutSummaryView(data: finishedSummary, onDone: {
                    rootTabSelection.wrappedValue = .home
                    dismiss()
                })
            } else if showCountdown {
                PreWorkoutCountdownView(
                    seconds: settings.preWorkoutCountdown,
                    soundsEnabled: settings.workoutSounds,
                    onStart: { showCountdown = false; beginAfterCountdown() },
                    onCancel: {
                        cancelled = true
                        model.stopWatchWorkout()
                        dismiss()
                    })
            } else if showWarmup {
                CardioGuidedPhaseOverlay(
                    phase: .warmup,
                    minutes: warmupMinutes,
                    type: type,
                    idPrefix: "warmupCardio") { _ in
                        showWarmup = false
                        startIfNeeded()
                    }
            } else {
                ZStack {
                    OutdoorCardioLiveScreen(
                        type: type,
                        goalMeters: goalMeters,
                        clock: clock,
                        recorder: recorder,
                        onPauseToggle: togglePause,
                        onEnd: requestEnd,
                        onCancel: {
                            cancelled = true
                            if let id = phoneSessionID { model.endPhoneCardio(id) }
                            model.stopWatchWorkout()
                            _ = recorder?.end()
                            dismiss()
                        },
                        onTick: { recorder?.tick(); phoneTick() })
                    if showCooldown {
                        CardioGuidedPhaseOverlay(
                            phase: .cooldown,
                            minutes: cooldownMinutes,
                            type: type,
                            idPrefix: "cooldownCardio",
                            liveMetric: AnyView(OutdoorLiveHRView(
                                recorder: recorder,
                                intensityProfile: liveIntensityProfile))) { _ in
                                cooldownDone = true
                                showCooldown = false
                                Task { await end() }
                            }
                    }
                }
                .keepAwake()
                .onAppear {
                    // Again after Get Ready or a warm-up covered this screen.
                    model.phoneCardioHasLiveView = true
                    guard !didConfigureStart else { return }
                    didConfigureStart = true
                    if adoptParked() { return }
                    if countsDown, settings.preWorkoutCountdown > 0 { showCountdown = true } else { beginAfterCountdown() }
                }
                .onDisappear {
                    model.phoneCardioHasLiveView = false
                    if parkIfMinimized() { return }
                    if recorder?.isRecording == true { model.location.stop() }
                }
            }
        }
    }

    private var liveIntensityProfile: CardioIntensityProfile {
        if let maximum = settings.cardioMaximumHROverride, maximum > 0 {
            return CardioIntensityProfile(restingHR: nil, maximumHR: maximum,
                                          maximumHRSource: .userEntered)
        }
        return .ageEstimated(age: settings.userAge)
    }

}

// MARK: - Live surface (isolated observations)

private struct OutdoorCardioLiveScreen: View {
    let type: CardioType
    let goalMeters: Double?
    let clock: WorkoutClock
    let recorder: CardioRecorder?
    let onPauseToggle: () -> Void
    let onEnd: () -> Void
    let onCancel: () -> Void
    let onTick: () -> Void
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings

    @State private var showingRoute = false
    @State private var showingHR = false
    @State private var showingSounds = false
    @State private var confirmingCancel = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    CardioLiveTopBar(onDismiss: { if clock.isPaused { dismiss() } },
                                     canDismiss: clock.isPaused) {
                        Button("Route") { showingRoute = true }
                            .accessibilityIdentifier("outdoor.menu.route")
                        Button("Heart rate") { showingHR = true }
                            .accessibilityIdentifier("outdoor.menu.hr")
                        Button("Workout sounds") { showingSounds = true }
                            .accessibilityIdentifier("outdoor.menu.sounds")
                        Button("Cancel", role: .destructive) { confirmingCancel = true }
                            .accessibilityIdentifier("outdoor.menu.cancel")
                    }
                    if clock.isPaused && model.phoneCardioAutoPaused {
                        AutoPausedBanner(idPrefix: "outdoor")
                    }
                    OutdoorLiveMetricsSection(type: type, clock: clock, recorder: recorder)
                    if let recorder, !recorder.laps.isEmpty {
                        OutdoorLapRow(recorder: recorder)
                    }
                    if let sensors = recorder?.latestSensors { OutdoorSensorRow(reading: sensors) }
                    if let goalMeters {
                        OutdoorGoalView(recorder: recorder, goalMeters: goalMeters)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
            .background(CadenceTheme.background.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CadenceBottomBar {
                    CardioLiveActionBar(
                        isPaused: clock.isPaused,
                        onPauseToggle: onPauseToggle,
                        onEnd: onEnd,
                        onMinimize: { dismiss() },
                        onLap: {
                            guard recorder?.markLap() != nil else { return }
                            model.phoneCardioUserAction()
                            Haptics.play(.setLogged)
                        },
                        idPrefix: "outdoor")
                }
            }
            .sheet(isPresented: $showingRoute) {
                CardioInfoSheet(title: "Route") {
                    OutdoorRouteMapView(location: model.location, recorder: recorder)
                        .frame(minHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius,
                                                    style: .continuous))
                        .accessibilityIdentifier("outdoor.map")
                }
            }
            .sheet(isPresented: $showingHR) {
                CardioInfoSheet(title: "Heart rate") {
                    OutdoorLiveHRView(recorder: recorder,
                                      intensityProfile: liveIntensityProfile)
                }
            }
            .sheet(isPresented: $showingSounds) {
                CardioInfoSheet(title: "Sounds") {
                    Toggle("Workout sounds", isOn: Binding(
                        get: { settings.workoutSounds },
                        set: { settings.workoutSounds = $0 }))
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                    SplitCueToggle()
                }
            }
        }
        .interactiveDismissDisabled(!CardioPresentation.live(isPaused: clock.isPaused).allowsInteractiveMinimize)
        .onChange(of: clock.isPaused) { _, paused in announceCardioPaused(paused) }
        .confirmationDialog("Discard this workout?", isPresented: $confirmingCancel,
                            titleVisibility: .visible) {
            Button("Discard Workout", role: .destructive) { onCancel() }
            Button("Keep going", role: .cancel) {}
        }
        .background(PhoneCardioTickTicker(onTick: onTick))
    }

    private var liveIntensityProfile: CardioIntensityProfile {
        if let maximum = settings.cardioMaximumHROverride, maximum > 0 {
            return CardioIntensityProfile(restingHR: nil, maximumHR: maximum,
                                          maximumHRSource: .userEntered)
        }
        return .ageEstimated(age: settings.userAge)
    }
}

private struct OutdoorLiveMetricsSection: View {
    let type: CardioType
    let clock: WorkoutClock
    let recorder: CardioRecorder?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let elapsed = clock.elapsed(now: now)
            let distance = recorder?.distanceMeters ?? 0
            // What the runner is doing now; the average once they have stopped.
            let average = CardioMath.paceSecPerKm(distanceMeters: distance, seconds: elapsed)
            let pace = recorder?.currentPace ?? average
            let base = CardioLiveMetricPresenter.metrics(
                type: type,
                indoor: false,
                elapsed: elapsed,
                distanceMeters: distance > 0 ? distance : nil,
                paceSecPerKm: pace,
                speedMetersPerSecond: pace.map { 1_000 / $0 },
                heartRateBPM: recorder?.currentBPM,
                splitSecPer500m: type == .rowing ? pace.map { $0 / 2 } : nil)
            let metrics = RedesignCardioLivePresenter.metrics(from: base)
            CardioLiveMetricStack(metrics: metrics, idPrefix: "outdoor")
        }
    }
}

private struct OutdoorLiveHRView: View {
    let recorder: CardioRecorder?
    let intensityProfile: CardioIntensityProfile

    var body: some View {
        WatchAwareLiveHRBigView(bpm: recorder?.currentBPM, zone: recorder?.zone ?? 0,
                                avgHR: recorder?.avgHR, idPrefix: "outdoor",
                                intensityProfile: intensityProfile)
    }
}

/// Live numbers from paired bike sensors.
private struct OutdoorSensorRow: View {
    let reading: BikeSensorDecoder.Reading

    var body: some View {
        HStack(spacing: 16) {
            if let cadence = reading.cadence { Label("\(Int(cadence.rounded())) rpm", systemImage: "arrow.trianglehead.clockwise") }
            if let power = reading.power { Label("\(Int(power.rounded())) W", systemImage: "bolt") }
        }
        .cadenceFont(.bodySemibold)
        .monospacedDigit()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("outdoor.sensors")
    }
}

/// The lap being run now and the one before it.
private struct OutdoorLapRow: View {
    let recorder: CardioRecorder

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let finished = recorder.laps.reduce(0) { $0 + $1.activeSeconds }
            HStack(spacing: 8) {
                Text("Lap \(recorder.laps.count + 1)").foregroundStyle(CadenceTheme.textSecondary)
                Text(verbatim: Format.duration(max(0, recorder.movingSeconds(at: context.date) - finished)))
                    .monospacedDigit()
                Spacer(minLength: 8)
                if let last = recorder.laps.last {
                    Text("Last \(Format.duration(last.activeSeconds))").foregroundStyle(CadenceTheme.textSecondary)
                }
            }
            .cadenceFont(.bodySemibold)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("outdoor.laps")
        }
    }
}

private struct OutdoorGoalView: View {
    let recorder: CardioRecorder?
    let goalMeters: Double

    var body: some View {
        if let p = CardioMath.goalProgress(distanceMeters: recorder?.distanceMeters ?? 0,
                                           goalMeters: goalMeters) {
            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Text("Goal \(Format.distance(goalMeters))").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    Spacer(minLength: 8)
                    Text(p.fraction >= 1 ? "Goal met ✓" : "\(Format.distance(p.remainingMeters)) to go")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(p.fraction >= 1 ? CadenceTheme.success : CadenceTheme.textSecondary)
                }
                ProgressView(value: p.fraction).tint(CadenceTheme.success)
            }
            .padding(.horizontal, 4)
            .accessibilityIdentifier("outdoor.goal")
        }
    }
}

private struct OutdoorRouteMapView: View {
    let location: LocationTracker
    let recorder: CardioRecorder?

    private var coordinates: [CLLocationCoordinate2D] {
        location.fixes.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
    }

    var body: some View {
        Map(position: .constant(.userLocation(fallback: .automatic))) {
            UserAnnotation()
            if coordinates.count > 1 {
                MapPolyline(coordinates: coordinates).stroke(.blue, lineWidth: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Route map, \(Format.distance(recorder?.distanceMeters ?? 0))")
    }
}
