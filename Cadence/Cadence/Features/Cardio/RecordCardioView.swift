import SwiftUI
import Combine
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Live iPhone workout recording (FR-2.2–2.5), restyled for the redesign's
/// CardioLive / CardioPaused screens (SPEC §4.8).
struct RecordCardioView: View {
    var initialType: CardioType? = nil
    var tracksGPS: Bool? = nil
    var customTitle: String? = nil
    var captureHR = false
    var estimatedIntensity: EstimatedCardioIntensity? = nil
    var showsCoachSays = true
    var warmupMinutes: Int = 0
    var cooldownMinutes: Int = 0
    var onSaved: (CardioWorkout) -> Void = { _ in }

    @Environment(\.modelContext) var context
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @Environment(\.rootTabSelection) var rootTabSelection

    @State var recorder: CardioRecorder?
    @State var started = false
    @State var finishedSummary: WorkoutSummaryData?
    @State var cancelled = false
    @State var phoneSessionID: UUID?
    @State private var didConfigureStart = false
    @State var showWarmup = false
    @State var showCooldown = false
    @State var cooldownDone = false

    let types: [CardioType] = [.run, .cycle, .rowing, .walk, .boxing]

    var body: some View {
        Group {
            if let finishedSummary {
                WorkoutSummaryView(data: finishedSummary, onDone: {
                    rootTabSelection.wrappedValue = .home
                    dismiss()
                })
            } else if showWarmup {
                CardioGuidedPhaseOverlay(
                    phase: .warmup,
                    minutes: warmupMinutes,
                    type: initialType ?? .other,
                    idPrefix: "warmupRecord") { _ in
                        showWarmup = false
                        beginRecorder()
                    }
            } else {
                ZStack {
                    Group {
                        if started, let recorder {
                            NavigationStack {
                                RecordCardioLiveScreen(
                                    recorder: recorder,
                                    showsCoachSays: showsCoachSays,
                                    onPauseToggle: { togglePause(recorder) },
                                    onEnd: { requestEnd(recorder) },
                                    onCancel: {
                                        cancelled = true
                                        if let id = phoneSessionID { model.endPhoneCardio(id) }
                                        model.stopWatchWorkout()
                                        _ = recorder.end()
                                        dismiss()
                                    })
                            }
                            .toolbar(.hidden, for: .navigationBar)
                        } else {
                            NavigationStack {
                                activityPicker
                                    .navigationTitle("Record Workout")
                                    .navigationBarTitleDisplayMode(.inline)
                                    .toolbar {
                                        ToolbarItem(placement: .cancellationAction) {
                                            CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") {
                                                cancelled = true
                                                if let id = phoneSessionID { model.endPhoneCardio(id) }
                                                model.stopWatchWorkout()
                                                dismiss()
                                            }
                                            .accessibilityIdentifier("record.cancel")
                                        }
                                    }
                            }
                        }
                    }
                    if showCooldown, let recorder {
                        CardioGuidedPhaseOverlay(
                            phase: .cooldown,
                            minutes: cooldownMinutes,
                            type: recorder.type,
                            idPrefix: "cooldownRecord",
                            liveMetric: AnyView(RecordCardioHRView(
                                recorder: recorder,
                                intensityProfile: liveIntensityProfile))) { _ in
                                cooldownDone = true
                                showCooldown = false
                                Task { await endWorkout(recorder) }
                            }
                    }
                }
            }
        }
        .background(PhoneCardioTickTicker { recorder?.tick(); phoneTick() })
        .interactiveDismissDisabled(started && !(recorder.map { CardioPresentation.live(isPaused: $0.isPaused).allowsInteractiveMinimize } ?? false))
        .onChange(of: recorder?.isPaused ?? false) { _, paused in announceCardioPaused(paused) }
        .onDisappear { model.phoneCardioHasLiveView = false; parkIfMinimized() }
        .keepAwake(started && finishedSummary == nil)
        .onAppear {
            guard !didConfigureStart else { return }
            didConfigureStart = true
            model.phoneCardioHasLiveView = true
            if adoptParked() { return }
            if warmupMinutes > 0 {
                showWarmup = true
            } else if let t = initialType, !started {
                startRecorder(t)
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

// MARK: - Live surface (observed only by leaf views)

private struct RecordCardioLiveScreen: View {
    let recorder: CardioRecorder
    let showsCoachSays: Bool
    let onPauseToggle: () -> Void
    let onEnd: () -> Void
    let onCancel: () -> Void
    @Environment(\.dismiss) var dismiss
    @Environment(AppModel.self) var model
    @Environment(AppSettings.self) var settings
    @State private var showingHR = false
    @State private var showingCoach = false
    @State private var showingSounds = false
    @State private var confirmingCancel = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CardioLiveTopBar(onDismiss: {
                    if recorder.isPaused { dismiss() }
                }, canDismiss: recorder.isPaused) {
                    Button("Heart rate") { showingHR = true }
                        .accessibilityIdentifier("record.menu.hr")
                    if showsCoachSays {
                        Button("Coach says") { showingCoach = true }
                            .accessibilityIdentifier("record.menu.coach")
                    }
                    Button("Workout sounds") { showingSounds = true }
                        .accessibilityIdentifier("record.menu.sounds")
                    Button("Cancel", role: .destructive) { confirmingCancel = true }
                        .accessibilityIdentifier("record.menu.cancel")
                }
                if recorder.isPaused && model.phoneCardioAutoPaused {
                    AutoPausedBanner(idPrefix: "record")
                }
                RecordCardioMetricsView(recorder: recorder)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                CardioLiveActionBar(
                    isPaused: recorder.isPaused,
                    onPauseToggle: onPauseToggle,
                    onEnd: onEnd,
                    onMinimize: { dismiss() },
                    idPrefix: "record")
            }
        }
        .sheet(isPresented: $showingHR) {
            CardioInfoSheet(title: "Heart rate") {
                VStack(alignment: .leading, spacing: 12) {
                    RecordCardioHRView(recorder: recorder,
                                       intensityProfile: liveIntensityProfile)
                    RecordCardioStrapRow(recorder: recorder)
                }
            }
        }
        .sheet(isPresented: $showingCoach) {
            CardioInfoSheet(title: "Coach says") {
                TimelineView(.periodic(from: .now, by: 60)) { _ in
                    CoachSaysView(context: Self.liveCoachSays(recorder))
                }
            }
        }
        .sheet(isPresented: $showingSounds) {
            CardioInfoSheet(title: "Sounds") {
                Toggle("Workout sounds", isOn: Binding(
                    get: { settings.workoutSounds },
                    set: { settings.workoutSounds = $0 }))
                    .frame(minHeight: CadenceTheme.rowMinHeight)
            }
        }
        .confirmationDialog("Discard this workout?", isPresented: $confirmingCancel,
                            titleVisibility: .visible) {
            Button("Discard Workout", role: .destructive) { onCancel() }
            Button("Keep going", role: .cancel) {}
        }
    }

    private var liveIntensityProfile: CardioIntensityProfile {
        if let maximum = settings.cardioMaximumHROverride, maximum > 0 {
            return CardioIntensityProfile(restingHR: nil, maximumHR: maximum,
                                          maximumHRSource: .userEntered)
        }
        return .ageEstimated(age: settings.userAge)
    }

    /// Buckets Coach says to elapsed-minute boundaries, not per-tick seconds.
    static func liveCoachSays(_ recorder: CardioRecorder) -> CoachSaysContext {
        CoachSaysContexts.cardio(
            title: recorder.type.displayName,
            elapsed: TimeInterval(recorder.elapsed),
            distanceM: recorder.usesGPS ? recorder.distanceMeters : nil,
            paceSecPerKm: recorder.usesGPS ? recorder.pace : nil,
            refreshKey: "\(recorder.elapsed / 60)")
    }
}

private struct RecordCardioMetricsView: View {
    let recorder: CardioRecorder

    private var metrics: [RedesignCardioMetric] {
        let base = CardioLiveMetricPresenter.metrics(
            type: recorder.type,
            indoor: !recorder.usesGPS,
            elapsed: TimeInterval(recorder.elapsed),
            distanceMeters: recorder.usesGPS ? recorder.distanceMeters : nil,
            paceSecPerKm: recorder.usesGPS ? recorder.pace : nil,
            speedMetersPerSecond: nil,
            heartRateBPM: recorder.currentBPM,
            splitSecPer500m: nil)
        return RedesignCardioLivePresenter.metrics(from: base)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            if let time = metrics.first(where: { $0.kind == .elapsed }) {
                RecordCardioElapsedView(recorder: recorder, value: time.value,
                                        identifier: "record.elapsed")
            }
            ForEach(metrics.filter { $0.kind != .elapsed && $0.kind != .pulse }) { metric in
                RedesignLiveMetric(title: LocalizedStringKey(metric.title),
                                   value: metric.value, unit: metric.unit,
                                   tint: tint(for: metric.kind),
                                   identifier: "record.\(metric.kind.rawValue)")
            }
            RecordCardioHRView(recorder: recorder, intensityProfile: nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tint(for kind: CardioLiveMetricKind) -> Color {
        switch kind {
        case .distance: return CadenceTheme.distance
        case .pace, .split, .speed: return CadenceTheme.pace
        default: return CadenceTheme.textPrimary
        }
    }
}

private struct RecordCardioElapsedView: View {
    let recorder: CardioRecorder
    var value: String? = nil
    var identifier: String? = nil

    var body: some View {
        RedesignLiveMetric(
            title: "Time",
            value: value ?? Format.duration(TimeInterval(recorder.elapsed)),
            tint: CadenceTheme.time,
            identifier: identifier ?? "record.elapsed")
    }
}

private struct RecordCardioHRView: View {
    let recorder: CardioRecorder
    let intensityProfile: CardioIntensityProfile?

    var body: some View {
        if let intensityProfile {
            WatchAwareLiveHRBigView(bpm: recorder.currentBPM, zone: recorder.zone, avgHR: recorder.avgHR,
                                    idPrefix: "record", intensityProfile: intensityProfile)
        } else {
            let bpm = recorder.currentBPM
            let display = LiveHRPresenter.bpmText(bpm)
            RedesignLiveMetric(
                title: "Heart rate",
                value: bpm.map { String(Int($0.rounded())) } ?? "—",
                unit: bpm == nil ? nil : "bpm",
                tint: CadenceTheme.heartRate,
                identifier: "record.hr")
                .accessibilityLabel(Text("Heart Rate"))
                .accessibilityValue(Text(verbatim: display))
        }
    }

}

private struct RecordCardioStrapRow: View {
    let recorder: CardioRecorder

    var body: some View {
        if recorder.strapConnected {
            Label("Strap connected", systemImage: "checkmark.circle.fill")
                .foregroundStyle(CadenceTheme.success).cadenceFont(.body)
                .accessibilityIdentifier("record.strapConnected")
        }
    }
}

/// Builds one immutable profile snapshot for a workout. Recent resting HR is a
/// small robust baseline (median of the latest seven valid days); the snapshot
/// is stored with the workout so later HealthKit changes do not rewrite history.
@MainActor
func cardioIntensityProfile(model: AppModel, settings: AppSettings) async -> CardioIntensityProfile {
    await model.refreshIntensityProfile(settings: settings)
}
