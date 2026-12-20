import SwiftUI
import Combine
import MapKit
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Purpose-built outdoor GPS screen for Run / Walk / Cycle (field-testing §05).
/// Live map with a growing route polyline, big distance + pace, HR/zone, and
/// wall-clock elapsed that survives backgrounding (a call / the phone in a
/// pocket). Reuses `CardioRecorder` + the shared `LocationTracker`.
///
/// Shows a pre-workout HR gate before starting, letting the user connect a
/// Bluetooth chest strap for live HR.
struct OutdoorCardioView: View {
    let type: CardioType
    /// Free-text label for an "Other Cardio" workout (feedback batch 6), else nil.
    var customTitle: String? = nil
    /// Optional distance goal in meters (feedback batch 8): shows live progress and
    /// is saved on the workout. nil ⇒ no goal.
    var goalMeters: Double? = nil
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

    @State private var recorder: CardioRecorder?
    @State private var clock = WorkoutClock()
    @State private var finishedSummary: WorkoutSummaryData?
    /// Set by Cancel so a discard is never mistaken for a minimize.
    @State private var cancelled = false
    /// Coordinator session id; inactivity is owned by `AppModel.phoneCardio`, not this view.
    @State private var phoneSessionID: UUID?

    var body: some View {
        if let finishedSummary {
            WorkoutSummaryView(data: finishedSummary, onDone: {
                rootTabSelection.wrappedValue = .home
                dismiss()
            })
        } else {
            OutdoorCardioLiveScreen(
                type: type,
                goalMeters: goalMeters,
                showsCoachSays: showsCoachSays,
                clock: clock,
                recorder: recorder,
                onPauseToggle: togglePause,
                onEnd: { Task { await end() } },
                onCancel: {
                    cancelled = true
                    if let id = phoneSessionID { model.endPhoneCardio(id) }
                    model.stopWatchWorkout()
                    _ = recorder?.end()
                    dismiss()
                },
                onTick: { recorder?.tick(); phoneTick() })
                .keepAwake()
                .onAppear { model.phoneCardioHasLiveView = true; if !adoptParked() { startIfNeeded() } }
                // Safety net: background GPS must never outlive this screen. The
                // End/Cancel paths already stop the tracker; this guards any other
                // dismissal so location is only ever active during a live workout.
                .onDisappear {
                    model.phoneCardioHasLiveView = false
                    if parkIfMinimized() { return } // minimized: GPS/route stay live
                    if recorder?.isRecording == true { model.location.stop() }
                }
        }
    }

    private func adoptParked() -> Bool {
        guard recorder == nil, let parked = model.parkedCardio.session, parked.route == .outdoor,
              let r = parked.recorder else { return false }
        _ = model.parkedCardio.take()
        recorder = r
        clock = parked.clock
        phoneSessionID = model.phoneCardio.session?.id
        return true
    }

    /// Paused dismissal minimizes: the recorder, clock and GPS route are handed
    /// to the parked store untouched. Returns whether the session was parked.
    private func parkIfMinimized() -> Bool {
        guard let r = recorder, !cancelled, finishedSummary == nil,
              r.isRecording, clock.isPaused else { return false }
        return model.parkedCardio.park(ParkedCardioSession(
            route: .outdoor, type: type, recorder: r, clock: clock,
            customTitle: customTitle, goalMeters: goalMeters, captureHR: captureHR))
    }

    private func startIfNeeded() {
        guard recorder == nil else { return }
        model.location.setHighAccuracy(settings.gpsHighAccuracy)
        model.location.requestAuthorization()
        let r = CardioRecorder(location: model.location, hrm: model.hrm)
        r.start(type: type)
        recorder = r
        clock = WorkoutClock(startedAt: r.startDate)
        phoneSessionID = model.beginPhoneCardio(
            type: type, route: "outdoor", start: r.startDate, profile: .outdoor,
            autoPauseEnabled: settings.lastCardioSettings.autoPause,
            context: PhoneCardioContext(recorder: r, customTitle: customTitle, goalMeters: goalMeters))
        WorkoutCues.startBeepSequence(enabled: settings.workoutSounds)
    }

    private func togglePause() {
        guard let r = recorder else { return }
        if clock.isPaused {
            guard model.phoneCardioMayResume(phoneSessionID) else { phoneTick(); return }
            clock.resume(); r.resume()
        } else {
            if let id = phoneSessionID { model.phoneCardioManualPause(id) }
            clock.pause(); r.pause()
        }
    }

    /// Reconcile first (a tick or foreground is never activity), mirror an automatic
    /// pause onto the wall clock at its original deadline, then feed real evidence.
    private func phoneTick() {
        guard let r = recorder, let id = phoneSessionID else { return }
        Task {
            await model.reconcilePhoneCardio()
            if let w = model.claimAutoEnded(id) {
                onSaved(w); finishedSummary = WorkoutSummaryData.from(cardio: w); return
            }
            if let pausedAt = model.phoneCardioAutoPausedAt(id), !clock.isPaused { clock.pause(now: pausedAt) }
            if !clock.isPaused {
                model.feedPhoneCardioEvidence(distanceMeters: r.distanceMeters, bpm: r.currentBPM)
            }
        }
    }

    private func end() async {
        guard let r = recorder else { dismiss(); return }
        // A watch session started at the HR gate outlives the recorder unless we
        // tear it down here (field-test batch 2026-08-20 issue 5).
        if let id = phoneSessionID { model.endPhoneCardio(id) }
        model.stopWatchWorkout()
        WorkoutCues.endBeepSequence(enabled: settings.workoutSounds)
        clock.end()
        var summary = r.end()
        summary.customTitle = customTitle
        summary.targetDistanceMeters = goalMeters
        let profile = await cardioIntensityProfile(model: model, settings: settings)
        summary.intensityProfile = profile
        summary.intensitySummary = CardioMinuteAccumulator.summarize(
            duration: summary.end.timeIntervalSince(summary.start),
            samples: summary.hrSamples, profile: profile)
        summary.applyEstimatedIntensity(estimatedIntensity)
        summary.metEstimate = METEstimator.cardio(type: summary.type,
                                                   duration: summary.end.timeIntervalSince(summary.start))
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

// MARK: - Live surface (isolated observations)

/// Shell reads only pause state from the clock; all per-second/GPS metrics live
/// in child views that observe the recorder or location directly.
private struct OutdoorCardioLiveScreen: View {
    let type: CardioType
    let goalMeters: Double?
    let showsCoachSays: Bool
    let clock: WorkoutClock
    let recorder: CardioRecorder?
    let onPauseToggle: () -> Void
    let onEnd: () -> Void
    let onCancel: () -> Void
    let onTick: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack { WallClockLabel(); Spacer() }
                    OutdoorLiveMetricsSection(type: type, clock: clock, recorder: recorder)
                    OutdoorLiveHRView(recorder: recorder, intensityProfile: liveIntensityProfile)
                    if let goalMeters {
                        OutdoorGoalView(recorder: recorder, goalMeters: goalMeters)
                    }
                    if showsCoachSays {
                        OutdoorCoachSaysHost(type: type, clock: clock, recorder: recorder)
                    }
                    OutdoorRouteMapView(location: model.location, recorder: recorder)
                        .frame(maxWidth: .infinity, minHeight: 200)
                        .clipShape(RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
                        .accessibilityIdentifier("outdoor.map")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.vertical, CadenceTheme.pageTopInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(type.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { onCancel() }
                        .accessibilityIdentifier("outdoor.cancel")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CadenceBottomBar {
                    VStack(spacing: CadenceTheme.bottomBarGap) {
                        WorkoutControlBar(
                            isPaused: clock.isPaused,
                            onPauseToggle: onPauseToggle,
                            onEnd: onEnd,
                            idPrefix: "outdoor"
                        )
                        if clock.isPaused && model.phoneCardioAutoPaused { AutoPausedBanner(idPrefix: "outdoor") }
                        if clock.isPaused {
                            ReturnToTodayButton(idPrefix: "outdoor") { dismiss() }
                        }
                    }
                }
            }
        }
        .interactiveDismissDisabled(!CardioPresentation.live(isPaused: clock.isPaused).allowsInteractiveMinimize)
        .onChange(of: clock.isPaused) { _, paused in announceCardioPaused(paused) }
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
            let pace = CardioMath.paceSecPerKm(distanceMeters: distance, seconds: elapsed)
            let metrics = CardioLiveMetricPresenter.metrics(
                type: type,
                indoor: false,
                elapsed: elapsed,
                distanceMeters: distance > 0 ? distance : nil,
                paceSecPerKm: pace,
                speedMetersPerSecond: distance > 0 && elapsed > 0 ? distance / elapsed : nil,
                heartRateBPM: recorder?.currentBPM,
                splitSecPer500m: type == .rowing ? pace.map { $0 / 2 } : nil)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                GridItem(.flexible(), spacing: 12)],
                      spacing: 12) {
                ForEach(metrics.filter { $0.kind != .pulse }) { metric in
                    bigMetric(metric.value, metric.title,
                              id: metric.accessibilityIdentifier,
                              accessibilityLabel: metric.title)
                }
            }
        }
    }

    private func bigMetric(_ value: String, _ title: String, id: String,
                           accessibilityLabel: String? = nil) -> some View {
        VStack(spacing: 4) {
            Text(value).cadenceFont(.title).monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
                .accessibilityIdentifier(id)
            Text(title).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(accessibilityLabel ?? title))
        .accessibilityValue(Text(value))
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight)
        .padding(.vertical, 12)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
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

private struct OutdoorCoachSaysHost: View {
    let type: CardioType
    let clock: WorkoutClock
    let recorder: CardioRecorder?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            CoachSaysView(context: Self.liveCoachSays(type: type, clock: clock, recorder: recorder))
        }
    }

    /// Buckets Coach says refreshes to elapsed minutes, keeping `/ 60`.
    static func liveCoachSays(type: CardioType, clock: WorkoutClock,
                              recorder: CardioRecorder?) -> CoachSaysContext {
        let elapsed = clock.elapsed(now: Date())
        return CoachSaysContexts.cardio(
            title: type.displayName,
            elapsed: elapsed,
            distanceM: recorder?.distanceMeters,
            paceSecPerKm: recorder.flatMap {
                CardioMath.paceSecPerKm(distanceMeters: $0.distanceMeters, seconds: elapsed)
            },
            refreshKey: "\(Int(elapsed / 60))")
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
