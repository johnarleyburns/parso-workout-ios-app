import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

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
    @State private var showSummary = false
    @State private var page: Page = .main

    enum Page: Hashable { case controls, main, heart }

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.scenePhase) private var scenePhase
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchAppSettings

    private var pageIndex: Int {
        switch page {
        case .controls: 0
        case .main: 1
        case .heart: 2
        }
    }

    init(plan: IntervalPlan, kind: String, type: CardioType? = nil,
         spec: WorkoutConfigurationSpec? = nil,
         scheduledOccurrence: WatchScheduledOccurrenceProvenance? = nil,
         onDone: @escaping () -> Void = {}) {
        self.plan = plan
        self.kind = kind
        self.type = type ?? (kind.localizedCaseInsensitiveContains("boxing") ? .boxing : .hiit)
        self.spec = spec
        self.scheduledOccurrence = scheduledOccurrence
        self.onDone = onDone
        _runner = State(initialValue: IntervalRunner(plan: plan))
        _haptics = State(initialValue: WatchIntervalHaptics())
    }

    var body: some View {
        Group {
            if showSummary {
                summaryView
            } else {
                // Update the runner itself rather than rebuilding the whole
                // pager every half second; scrolling on the Heart page used to
                // fight those invalidations.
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
        }
        .onDisappear {
            if scenePhase != .background {
                watchManager.finishCardioSession(save: false)
            }
            haptics.stop()
        }
        .ownsWatchWorkoutSession()
    }

    // MARK: - Pager (I1: Controls ◂ Interval ▸ Heart, like strength and steady cardio)

    private var pager: some View {
        TabView(selection: $page) {
            controlsPage.tag(Page.controls)
            intervalPage.tag(Page.main)
            WatchHeartPage().tag(Page.heart)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .watchPageIndex(current: pageIndex, count: 3)
        .environment(\.watchPagePosition, WatchPagePosition(current: pageIndex, count: 3))
    }

    /// Watch redesign §5 I1 — black canvas with the phase accent in the icon and
    /// progress; protocol, phase, round/total, countdown, pulse and segment
    /// progress stay in reading order.
    private var intervalPage: some View {
        let tone = WatchIntervalPhaseTone.tone(for: runner.colorState)
        return VStack(spacing: 4) {
            Text(titleLine)
                .font(WatchType.bodyBold)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 2)
            Text(phaseHeadline)
                .font(WatchType.bodyBold)
                .foregroundStyle(toneColor(tone))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            WatchMetricText(text: formatTime(runner.phaseRemaining))
                .accessibilityIdentifier("intervalCountdown")
            if !isLuminanceReduced {
                heartLine
                WatchLinearProgressBar(progress: overallProgress, tint: toneColor(tone))
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                nextPhaseLine
            }
            if spec?.usesGPS == true {
                Label(Format.distance(watchManager.distanceMeters), systemImage: "location.fill")
                    .font(WatchType.captionSemibold)
                    .accessibilityIdentifier("watchInterval.distance")
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(intervalAccessibilityLabel)
    }


    private var intervalAccessibilityLabel: Text {
        let base = Text("\(runner.phaseLabel), \(formatTime(runner.phaseRemaining)) left, \(titleLine), \(roundLabel)")
        let pulse: Text
        if let bpm = watchManager.currentBPM, bpm > 0 {
            pulse = Text("Heart rate \(Int(bpm)) beats per minute")
        } else {
            pulse = Text("Heart rate unavailable")
        }
        if let zone = heartZone {
            return base + Text(verbatim: ", ") + pulse + Text(verbatim: " · ") + Text(verbatim: "Z\(zone)")
        }
        return base + Text(verbatim: ", ") + pulse
    }

    private var currentPhaseIndex: Int {
        guard let id = runner.currentPhaseID,
              let index = plan.phases.firstIndex(where: { $0.id == id }) else { return 0 }
        return index
    }

    private var overallProgress: Double {
        guard plan.totalDuration > 0 else { return 0 }
        return min(1, max(0, runner.elapsed / plan.totalDuration))
    }

    /// Stable header: the protocol being run ("Tabata"); never changes between phases.
    private var titleLine: String {
        plan.name.isEmpty ? kind : plan.name
    }

    private var phaseHeadline: String {
        guard let kind = runner.phaseKind else { return String(localized: "Complete") }
        if kind == .work {
            return "\(runner.phaseLabel) · \(roundLabel)"
        }
        return runner.phaseLabel.isEmpty ? roundLabel : "\(runner.phaseLabel) · \(roundLabel)"
    }

    private var heartLine: some View {
        HStack(spacing: 4) {
            Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
            Text(verbatim: bpmLine).monospacedDigit()
        }
        .font(WatchType.bodySemibold)
        .foregroundStyle(WatchTone.primary)
        .accessibilityElement(children: .combine)
    }

    private var bpmLine: String {
        let bpm = watchManager.currentBPM.map { "\(Int($0)) BPM" } ?? "-- BPM"
        guard let zone = heartZone else { return bpm }
        return "\(bpm) · Z\(zone)"
    }

    @ViewBuilder
    private var nextPhaseLine: some View {
        if let next = nextPhase {
            WatchConceptNextPhaseLine(label: next.label,
                                      duration: formatTime(next.duration))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("watchInterval.next")
        }
    }

    private var nextPhase: IntervalPhase? {
        let index = currentPhaseIndex + 1
        guard runner.phaseKind != nil, plan.phases.indices.contains(index) else { return nil }
        return plan.phases[index]
    }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchAppSettings.userAge))
    }

    private var controlsPage: some View {
        VStack(spacing: 2) {
            WatchPageHeader(title: "Workout")
            ScrollView {
                VStack(spacing: 6) {
                    Text(formatTime(runner.overallRemaining))
                        .font(WatchType.bodyBold.monospacedDigit())
                        .foregroundStyle(WatchTone.accent)
                        .accessibilityLabel(Text("\(formatTime(runner.overallRemaining)) left in the workout"))
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        controlTile(runner.isPaused ? "Resume" : "Pause",
                                    systemImage: runner.isPaused ? "play.fill" : "pause.fill",
                                    tint: .yellow,
                                    identifier: "watchInterval.pause") { togglePause() }
                        controlTile("End", systemImage: WatchPhasePresentation.endSystemImage,
                                    destructive: true,
                                    identifier: "watchInterval.end") { isShowingConfirmEnd = true }
                        controlTile("Skip phase", systemImage: "forward.end.fill",
                                    tint: WatchTone.intervals,
                                    identifier: "watchInterval.skip") { skipPhase(); page = .main }
                        controlTile("1 min", systemImage: "plus",
                                    tint: WatchTone.accent,
                                    identifier: "watchInterval.addMinute") { addOneMinute(); page = .main }
                    }
                }
                .padding(.horizontal, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func controlTile(_ title: LocalizedStringKey, systemImage: String,
                             destructive: Bool = false, tint: Color = .primary,
                             identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(WatchType.title)
                    .foregroundStyle(destructive ? WatchTone.heart : tint)
                Text(title)
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(WatchTone.surface))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - Summary

    private var summaryView: some View {
        WatchSummaryScrollView {
          VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(WatchType.title)
                .foregroundStyle(.green)
            Text("Complete")
                .font(WatchType.bodyBold)

            if let s = watchManager.savedSummary {
                WatchCardioCompletionSummaryContent(
                    summary: s,
                    profile: watchAppSettings.resolvedCardioIntensityProfile,
                    durationLabel: String(localized: "Duration")
                ) { EmptyView() }
            }

            Button("Done") {
                if let s = watchManager.savedSummary {
                    watchManager.enqueueCardioCompletion(type: type, summary: s)
                }
                watchManager.finishCardioSession(save: true)
                onDone()
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .accessibilityIdentifier("watchSummary.done")
          }
          .padding(.vertical, 8)
        }
    }

    // MARK: Color mapping

    private func toneColor(_ tone: WatchIntervalPhaseTone) -> Color {
        switch tone {
        case .work: WatchTone.heart
        case .ending: WatchTone.intervals
        case .rest: WatchTone.accent
        case .easy: WatchTone.cardio
        }
    }

    private var roundLabel: String {
        guard let kind = runner.phaseKind else { return String(localized: "Complete") }
        let workRounds = plan.workRounds
        let currentRound = plan.currentWorkRound(atElapsed: runner.elapsed)
        switch kind {
        case .work: return String(localized: "Round \(currentRound)/\(workRounds)")
        case .rest: return String(localized: "Rest (\(currentRound)/\(workRounds))")
        case .warmup: return String(localized: "Warm-up")
        case .cooldown: return String(localized: "Cool-down")
        }
    }

    // MARK: Actions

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

    private func addOneMinute() { runner.addTime(60) }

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

    private func formatTime(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private var isBoxingInterval: Bool {
        type == .boxing || kind.localizedCaseInsensitiveContains("boxing")
            || plan.name.localizedCaseInsensitiveContains("boxing")
    }
}
