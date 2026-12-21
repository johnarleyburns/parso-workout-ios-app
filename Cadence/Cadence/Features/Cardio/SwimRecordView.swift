import SwiftUI
import Combine
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Pool swim recorder (round4b feedback #3): time + lap count only — no GPS,
/// distance, or calorie estimate. Set a lap goal, start the clock, tap to count
/// laps, then End to save. Deliberately minimal, per "just time and number of
/// target laps, nothing complex."
struct SwimRecordView: View {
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

    @State private var started = false
    @State private var startDate = Date()
    @State private var targetLaps = 20
    @State private var laps = 0
    @State private var mode: CardioTrainingMode = .steady
    @State private var interval = CardioIntervalSelection(storedID: nil)
    @State private var intervalPlan: IntervalPlan?
    @State private var finishedSummary: WorkoutSummaryData?
    /// Swim has no recorder: pause freezes the wall-clock elapsed.
    @State private var pausedAt: Date?
    @State private var pausedTotal: TimeInterval = 0
    @State private var cancelled = false
    /// Coordinator session id; inactivity is owned by `AppModel.phoneCardio`, not this view.
    @State private var phoneSessionID: UUID?

    var body: some View {
        Group {
            if let intervalPlan {
                IntervalView(plan: intervalPlan, saveType: .swim,
                             captureHR: settings.useHRMonitoring,
                             estimatedIntensity: estimatedIntensity,
                             showsCoachSays: showsCoachSays,
                             onSaved: onSaved)
            } else if let finishedSummary {
                // The swim is already saved; show its summary (laps + duration).
                WorkoutSummaryView(data: finishedSummary, onDone: {
                    rootTabSelection.wrappedValue = .home
                    dismiss()
                })
            } else {
                NavigationStack {
                    Group {
                        if started {
                            SwimLiveScreen(
                                startDate: startDate,
                                pausedAt: pausedAt,
                                pausedTotal: pausedTotal,
                                laps: $laps,
                                targetLaps: targetLaps,
                                showsCoachSays: showsCoachSays,
                                onPauseToggle: togglePause,
                                onEnd: endSwim,
                                onCancel: {
                                    cancelled = true
                                    if let id = phoneSessionID { model.endPhoneCardio(id) }
                                    dismiss()
                                },
                                onTick: phoneTick)
                        } else {
                            setupScreen
                        }
                    }
                    .navigationTitle(started ? "Swimming" : "Swim")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar(started ? .hidden : .visible, for: .navigationBar)
                    .toolbar {
                        if !started {
                            ToolbarItem(placement: .cancellationAction) {
                                CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { cancelled = true; if let id = phoneSessionID { model.endPhoneCardio(id) }; dismiss() }.accessibilityIdentifier("swim.cancel")
                            }
                        }
                    }
                }
            }
        }
        .interactiveDismissDisabled(started && !CardioPresentation.live(isPaused: pausedAt != nil).allowsInteractiveMinimize)
        .onChange(of: pausedAt != nil) { _, paused in announceCardioPaused(paused) }
        .onAppear {
            model.phoneCardioHasLiveView = true
            interval = settings.cardioIntervalSelection
            adoptParked()
        }
        .onDisappear { model.phoneCardioHasLiveView = false; parkIfMinimized() }
        .onChange(of: laps) { _, new in
            // Lap taps are explicit user actions (the only safe swim evidence).
            if let id = phoneSessionID { model.phoneCardioContexts[id]?.laps = new }
            model.phoneCardioUserAction()
        }
        .keepAwake(started && finishedSummary == nil)
    }

    private func adoptParked() {
        guard !started, let parked = model.parkedCardio.session, parked.route == .swim else { return }
        _ = model.parkedCardio.take()
        startDate = parked.startDate
        laps = parked.laps
        targetLaps = parked.targetLaps
        pausedTotal = parked.clock.pausedAccumulated
        pausedAt = parked.clock.pausedSince
        started = true
        phoneSessionID = model.phoneCardio.session?.id
    }

    private func parkIfMinimized() {
        guard started, !cancelled, finishedSummary == nil, let pausedAt else { return }
        model.parkedCardio.park(ParkedCardioSession(
            route: .swim, type: .swim,
            clock: WorkoutClock(startedAt: startDate, pausedAccumulated: pausedTotal, pausedSince: pausedAt),
            laps: laps, targetLaps: targetLaps, startDate: startDate))
    }

    private func togglePause() {
        if let p = pausedAt {
            guard model.phoneCardioMayResume(phoneSessionID) else { phoneTick(); return }
            pausedTotal += Date().timeIntervalSince(p); pausedAt = nil
        } else {
            if let id = phoneSessionID { model.phoneCardioManualPause(id) }
            pausedAt = Date()
        }
    }

    /// Swim has no sensors the recorder can trust, so it uses the timer fallback: lap taps
    /// and controls are the only evidence, and the automatic pause is visible.
    private func phoneTick() {
        guard let id = phoneSessionID else { return }
        Task {
            await model.reconcilePhoneCardio()
            if let w = model.claimAutoEnded(id) {
                onSaved(w); finishedSummary = WorkoutSummaryData.from(cardio: w); return
            }
            if let p = model.phoneCardioAutoPausedAt(id), pausedAt == nil { pausedAt = p }
        }
    }

    private var setupScreen: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                HStack {
                    Spacer()
                    Image(systemName: "figure.pool.swim")
                        .scaledSystemFont(64, relativeTo: .largeTitle)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityHidden(true)
                    Spacer()
                }
                CardioModeCompactPicker(mode: $mode, interval: $interval)
                if mode == .steady {
                    Stepper(value: $targetLaps, in: 1...200) {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Text("Target laps")
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text("\(targetLaps)").monospacedDigit()
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                    }
                    .accessibilityIdentifier("swim.targetLaps")
                }

                HStack {
                    @Bindable var settings = settings
                    Toggle("Use HR monitoring", isOn: $settings.useHRMonitoring)
                        .accessibilityIdentifier("swim.hrToggle")
                }

                Button {
                    if mode == .intervals {
                        settings.lastIntervalProtocolID = interval.protocolID
                        intervalPlan = interval.plan
                        return
                    }
                    startDate = Date(); started = true
                    let ctx = PhoneCardioContext(recorder: nil)
                    ctx.targetLaps = targetLaps
                    phoneSessionID = model.beginPhoneCardio(
                        type: .swim, route: "swim", start: startDate, profile: .timerOnly,
                        autoPauseEnabled: settings.lastCardioSettings.autoPause, context: ctx)
                } label: {
                    Label(mode == .intervals ? "Start \(interval.title)" : "Start",
                          systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle(tint: .blue))
                .accessibilityIdentifier("swim.start")
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.vertical, CadenceTheme.pageTopInset)
        }
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
    }

    private func endSwim() {
        // A watch session started at the HR gate outlives the recorder unless we
        // tear it down here (field-test batch 2026-08-20 issue 5).
        if let id = phoneSessionID { model.endPhoneCardio(id) }
        model.stopWatchWorkout()
        if let p = pausedAt { pausedTotal += Date().timeIntervalSince(p); pausedAt = nil }
        // Paused time is excluded from the saved span.
        let end = Date().addingTimeInterval(-pausedTotal)
        Task {
            let profile = await cardioIntensityProfile(model: model, settings: settings)
            let duration = end.timeIntervalSince(startDate)
            var intensity = CardioMinuteAccumulator.summarize(duration: duration, samples: [], profile: profile)
            if let estimatedIntensity {
                intensity = estimatedIntensity.minuteSummary(duration: duration)
            }
            let summary = CardioWorkoutSummary(id: UUID(), type: .swim, start: startDate, end: end,
                                               hrSamples: [], route: [], intensityProfile: profile,
                                               intensitySummary: intensity,
                                               metEstimate: METEstimator.cardio(type: .swim, duration: duration))
            if let saved = try? WorkoutRepository.saveSwim(
                id: summary.id,
                start: startDate, end: end,
                laps: laps, targetLaps: targetLaps,
                healthKitWorkoutUUID: nil,
                intensityProfile: summary.intensityProfile,
                intensitySummary: summary.intensitySummary,
                metEstimate: summary.metEstimate,
                in: context) {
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
}

// MARK: - Live surface (isolated observations)

private struct SwimLiveScreen: View {
    let startDate: Date
    let pausedAt: Date?
    let pausedTotal: TimeInterval
    @Binding var laps: Int
    let targetLaps: Int
    let showsCoachSays: Bool
    let onPauseToggle: () -> Void
    let onEnd: () -> Void
    let onCancel: () -> Void
    let onTick: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var confirmEnd = false
    @State private var confirmingCancel = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                CardioLiveTopBar(onDismiss: {
                    if pausedAt != nil { dismiss() }
                }, canDismiss: pausedAt != nil) {
                    Button(pausedAt == nil ? "Pause" : "Resume") { onPauseToggle() }
                        .accessibilityIdentifier("swim.menu.pause")
                    Button("Remove a lap") { if laps > 0 { laps -= 1 } }
                        .accessibilityIdentifier("swim.menu.removeLap")
                    Button("End workout", role: .destructive) { confirmEnd = true }
                        .accessibilityIdentifier("swim.menu.end")
                    Button("Cancel", role: .destructive) { confirmingCancel = true }
                        .accessibilityIdentifier("swim.menu.cancel")
                }
                if pausedAt != nil && model.phoneCardioAutoPaused {
                    AutoPausedBanner(idPrefix: "swim")
                }
                SwimElapsedView(startDate: startDate, pausedAt: pausedAt, pausedTotal: pausedTotal)
                SwimLapsView(laps: laps, targetLaps: targetLaps)
                if showsCoachSays {
                    SwimCoachSaysHost(startDate: startDate, pausedAt: pausedAt,
                                      pausedTotal: pausedTotal, laps: laps, targetLaps: targetLaps)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
            .padding(.top, CadenceTheme.pageTopInset)
            .padding(.bottom, CadenceTheme.pageBottomInset)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                if pausedAt != nil {
                    CardioLiveActionBar(isPaused: true, onPauseToggle: onPauseToggle,
                                        onEnd: onEnd, onMinimize: { dismiss() }, idPrefix: "swim")
                } else {
                    CadencePrimaryButton(title: "Lap", tint: CadenceTheme.cardio) {
                        Haptics.selection()
                        laps += 1
                    }
                    .accessibilityIdentifier("swim.lap")
                    .accessibilityLabel("Lap")
                }
            }
        }
        .confirmationDialog("End workout?", isPresented: $confirmEnd,
                            titleVisibility: .visible) {
            Button("End workout", role: .destructive) { onEnd() }
                .accessibilityIdentifier("workout.endConfirm")
            Button("Keep going", role: .cancel) {}
                .accessibilityIdentifier("workout.endCancel")
        }
        .confirmationDialog("Discard this workout?", isPresented: $confirmingCancel,
                            titleVisibility: .visible) {
            Button("Discard Workout", role: .destructive) { onCancel() }
            Button("Keep going", role: .cancel) {}
        }
        .background(PhoneCardioTickTicker(onTick: onTick))
    }
}

private enum SwimElapsedMath {
    static func elapsed(startDate: Date, pausedAt: Date?, pausedTotal: TimeInterval,
                        now: Date) -> TimeInterval {
        let ref = pausedAt ?? now
        return max(0, ref.timeIntervalSince(startDate) - pausedTotal)
    }
}

private struct SwimElapsedView: View {
    let startDate: Date
    let pausedAt: Date?
    let pausedTotal: TimeInterval

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let elapsed = SwimElapsedMath.elapsed(startDate: startDate, pausedAt: pausedAt,
                                                  pausedTotal: pausedTotal, now: context.date)
            RedesignLiveMetric(title: "Time", value: Format.duration(elapsed),
                               tint: CadenceTheme.time, identifier: "swim.elapsed")
        }
    }
}

private struct SwimLapsView: View {
    let laps: Int
    let targetLaps: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            RedesignLiveMetric(title: "Laps", value: "\(laps)",
                               tint: CadenceTheme.cardio, identifier: "swim.laps")
            Text(verbatim: "\(targetLaps) target")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityLabel(Text("Target \(targetLaps) laps"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SwimCoachSaysHost: View {
    let startDate: Date
    let pausedAt: Date?
    let pausedTotal: TimeInterval
    let laps: Int
    let targetLaps: Int

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let elapsed = SwimElapsedMath.elapsed(startDate: startDate, pausedAt: pausedAt,
                                                  pausedTotal: pausedTotal, now: context.date)
            CoachSaysView(context: CoachSaysContexts.cardio(
                title: String(localized: "Swim"),
                elapsed: elapsed,
                laps: laps,
                targetLaps: targetLaps,
                refreshKey: "\(Int(elapsed / 60))-\(laps)"))
        }
    }
}
