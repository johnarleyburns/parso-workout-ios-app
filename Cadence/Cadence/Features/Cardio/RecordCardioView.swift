import SwiftUI
import Combine
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Live iPhone workout recording (FR-2.2–2.5).
///
/// Shows a pre-workout HR gate before recording starts, mirroring
/// `IntervalView`'s pattern. In v1, live HR comes from a Bluetooth chest strap.
struct RecordCardioView: View {
    /// When set (from the Start Workout picker, field-testing §02), recording
    /// begins immediately for this type after the HR gate.
    var initialType: CardioType? = nil
    /// Overrides the activity's default GPS behavior for an explicit indoor
    /// session. Nil preserves the standalone recorder picker behavior.
    var tracksGPS: Bool? = nil
    var customTitle: String? = nil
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
    @State private var started = false
    @State private var finishedSummary: WorkoutSummaryData?
    /// Set by Cancel so a discard is never mistaken for a minimize.
    @State private var cancelled = false
    /// Coordinator session id; inactivity is owned by `AppModel.phoneCardio`, not this view.
    @State private var phoneSessionID: UUID?

    private let types: [CardioType] = [.run, .cycle, .rowing, .walk, .boxing]

    var body: some View {
        Group {
            if let finishedSummary {
                WorkoutSummaryView(data: finishedSummary, onDone: {
                    rootTabSelection.wrappedValue = .home
                    dismiss()
                })
            } else {
                NavigationStack {
                    Group {
                        if started, let recorder {
                            RecordCardioLiveScreen(
                                recorder: recorder,
                                showsCoachSays: showsCoachSays,
                                onPauseToggle: { togglePause(recorder) },
                                onEnd: { Task { await endWorkout(recorder) } })
                        } else {
                            activityPicker
                        }
                    }
                    .navigationTitle(started ? "Recording" : "Record Workout")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { cancelled = true; if let id = phoneSessionID { model.endPhoneCardio(id) }; model.stopWatchWorkout(); dismiss() }.accessibilityIdentifier("record.cancel")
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
            model.phoneCardioHasLiveView = true
            if adoptParked() { return }
            if let t = initialType, !started { startRecorder(t) }
        }
    }

    /// Reopening a minimized workout restores the exact recorder (elapsed, HR,
    /// route) rather than starting a second session.
    private func adoptParked() -> Bool {
        guard !started, let parked = model.parkedCardio.session, parked.route == .record,
              let r = parked.recorder else { return false }
        _ = model.parkedCardio.take()
        recorder = r
        started = true
        phoneSessionID = model.phoneCardio.session?.id
        return true
    }

    /// Reconcile first (a tick or foreground is never activity), then feed real evidence.
    private func phoneTick() {
        guard let r = recorder, let id = phoneSessionID else { return }
        Task {
            await model.reconcilePhoneCardio()
            if let w = model.claimAutoEnded(id) {
                onSaved(w); finishedSummary = WorkoutSummaryData.from(cardio: w); return
            }
            if !r.isPaused {
                model.feedPhoneCardioEvidence(distanceMeters: r.usesGPS ? r.distanceMeters : nil,
                                              bpm: r.currentBPM)
            }
        }
    }

    private func togglePause(_ r: CardioRecorder) {
        if r.isPaused {
            guard model.phoneCardioMayResume(phoneSessionID) else { phoneTick(); return }
            r.resume()
        } else {
            if let id = phoneSessionID { model.phoneCardioManualPause(id) }
            r.pause()
        }
    }

    /// Dismissal while paused (button or downward gesture) minimizes; it never
    /// ends or discards. Cancel, End and the summary are not minimizes.
    private func parkIfMinimized() {
        guard let r = recorder, started, !cancelled, finishedSummary == nil,
              r.isRecording, r.isPaused else { return }
        model.parkedCardio.park(ParkedCardioSession(
            route: .record, type: r.type, recorder: r, tracksGPS: r.usesGPS))
    }

    private func startRecorder(_ type: CardioType) {
        let r = CardioRecorder(location: model.location, hrm: model.hrm)
        r.start(type: type, usesGPS: tracksGPS)
        recorder = r
        started = true
        phoneSessionID = model.beginPhoneCardio(
            type: type, route: "record", start: r.startDate,
            profile: r.usesGPS ? .outdoor : .indoor,
            autoPauseEnabled: settings.lastCardioSettings.autoPause,
            context: PhoneCardioContext(recorder: r, customTitle: customTitle))
        WorkoutCues.startBeepSequence(enabled: settings.workoutSounds)
    }

    private var activityPicker: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                ForEach(types) { type in
                    Button {
                        startRecorder(type)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: type.symbol)
                                .cadenceFont(.title)
                                .foregroundStyle(CadenceTheme.accentText)
                                .accessibilityHidden(true)
                            Text(type.displayName).cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            if type.usesGPS {
                                Text("GPS").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 110)
                        .background(CadenceTheme.surface,
                                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("record.start.\(type.rawValue)")
                }
            }
            .padding(CadenceTheme.pagePaddingCompact)
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
    }

    private func endWorkout(_ recorder: CardioRecorder) async {
        // A watch session started at the HR gate outlives the recorder unless we
        // tear it down here (field-test batch 2026-08-20 issue 5).
        if let id = phoneSessionID { model.endPhoneCardio(id) }
        model.stopWatchWorkout()
        WorkoutCues.endBeepSequence(enabled: settings.workoutSounds)
        var summary = recorder.end()
        summary.customTitle = customTitle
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

// MARK: - Live surface (observed only by leaf views)

/// The live shell itself reads no changing recorder metrics, so the parent and
/// the surrounding navigation/sheet tree do not redraw every second.
private struct RecordCardioLiveScreen: View {
    let recorder: CardioRecorder
    let showsCoachSays: Bool
    let onPauseToggle: () -> Void
    let onEnd: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @Environment(AppSettings.self) private var settings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack { WallClockLabel(); Spacer() }
                Text(recorder.type.displayName)
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)

                RecordCardioMetricsView(recorder: recorder)
                RecordCardioElapsedView(recorder: recorder)
                RecordCardioHRView(recorder: recorder, intensityProfile: liveIntensityProfile)
                RecordCardioStrapRow(recorder: recorder)

                if showsCoachSays {
                    TimelineView(.periodic(from: .now, by: 60)) { _ in
                        CoachSaysView(context: Self.liveCoachSays(recorder))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.vertical, CadenceTheme.pageTopInset)
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                VStack(spacing: CadenceTheme.bottomBarGap) {
                    WorkoutControlBar(
                        isPaused: recorder.isPaused,
                        onPauseToggle: onPauseToggle,
                        onEnd: onEnd,
                        idPrefix: "record"
                    )
                    if recorder.isPaused && model.phoneCardioAutoPaused { AutoPausedBanner(idPrefix: "record") }
                    if recorder.isPaused {
                        ReturnToTodayButton(idPrefix: "record") { dismiss() }
                    }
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

    var body: some View {
        Group {
            if recorder.usesGPS {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    metric(String(localized: "Distance"), Format.distance(recorder.distanceMeters), id: "record.distance")
                    metric(String(localized: "Pace"), CardioMath.formatPace(secPerKm: recorder.pace), id: "record.pace")
                }
            }
        }
    }

    private func metric(_ title: String, _ value: String, id: String) -> some View {
        VStack(spacing: 4) {
            Text(title).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
            Text(value).cadenceFont(.title).monospacedDigit()
                .foregroundStyle(CadenceTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight)
        .padding(.vertical, 12)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
    }
}

private struct RecordCardioElapsedView: View {
    let recorder: CardioRecorder

    var body: some View {
        CadenceMetricText(text: Format.duration(TimeInterval(recorder.elapsed)))
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("record.elapsed")
    }
}

private struct RecordCardioHRView: View {
    let recorder: CardioRecorder
    let intensityProfile: CardioIntensityProfile

    var body: some View {
        WatchAwareLiveHRBigView(bpm: recorder.currentBPM, zone: recorder.zone, avgHR: recorder.avgHR,
                                idPrefix: "record", intensityProfile: intensityProfile)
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
