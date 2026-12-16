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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchAppSettings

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
        .tabViewStyle(.page)
    }

    /// Watch redesign §5 I1 — phase is colour **and** word (red Work, green Rest, amber when work is
    /// ending, blue for warm-up/cool-down), the countdown huge, the round in the title, heart rate
    /// and zone underneath. Always On drops the gradient and keeps the numbers.
    private var intervalPage: some View {
        let tone = WatchIntervalPhaseTone.tone(for: runner.colorState)
        return ZStack {
            if !isLuminanceReduced {
                RadialGradient(colors: [toneColor(tone).opacity(0.75), .black], center: .top,
                               startRadius: 0, endRadius: 190)
                    .ignoresSafeArea()
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: tone)
            }
            VStack(spacing: 2) {
                Text(titleLine)
                    .font(WatchType.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 2)
                Text(runner.phaseLabel)
                    .font(WatchType.bodyBold)
                    .foregroundStyle(toneInk(tone))
                WatchMetricText(text: formatTime(runner.phaseRemaining))
                    .accessibilityIdentifier("intervalCountdown")
                if spec?.usesGPS == true {
                    Label(Format.distance(watchManager.distanceMeters), systemImage: "location.fill")
                        .font(WatchType.captionSemibold)
                        .accessibilityIdentifier("watchInterval.distance")
                }
                heartLine
                if !isLuminanceReduced { zoneBar.padding(.horizontal, 14).padding(.top, 6) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(runner.phaseLabel), \(formatTime(runner.phaseRemaining)) left, \(titleLine), \(roundLabel)"))
    }

    /// Stable header: the protocol being run ("HIIT · Tabata"); never changes between phases.
    private var titleLine: String {
        plan.name.caseInsensitiveCompare(kind) == .orderedSame ? kind : "\(kind) · \(plan.name)"
    }

    private var heartLine: some View {
        HStack(spacing: 4) {
            Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
            Text(watchManager.currentBPM.map { "\(Int($0))" } ?? "--").monospacedDigit()
            if let zone = heartZone { Text(verbatim: "· Z\(zone)") }
        }
        .font(WatchType.bodySemibold)
        .accessibilityElement(children: .combine)
    }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchAppSettings.userAge))
    }

    private var zoneBar: some View {
        HStack(spacing: 3) {
            ForEach(1...5, id: \.self) { zone in
                Capsule()
                    .fill(zone <= (heartZone ?? 0) ? WatchTone.heart : Color.white.opacity(0.18))
                    .frame(height: 5)
            }
        }
        .accessibilityHidden(true)
    }

    private var controlsPage: some View {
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
                                identifier: "watchInterval.skip") { skipPhase(); page = .main }
                    controlTile("1 min", systemImage: "plus",
                                identifier: "watchInterval.addMinute") { addOneMinute(); page = .main }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func controlTile(_ title: LocalizedStringKey, systemImage: String,
                             destructive: Bool = false, tint: Color = .primary,
                             identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage).font(WatchType.title)
                Text(title).font(WatchType.captionSemibold).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(destructive ? Color.red : tint)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(RoundedRectangle(cornerRadius: 14)
                .fill(destructive ? Color.red.opacity(0.18) : WatchTone.surface))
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
        case .work: Color(red: 0.75, green: 0.16, blue: 0.11)
        case .ending: Color(red: 0.85, green: 0.55, blue: 0.08)
        case .rest: Color(red: 0.11, green: 0.6, blue: 0.3)
        case .easy: Color(red: 0.12, green: 0.35, blue: 0.75)
        }
    }

    private func toneInk(_ tone: WatchIntervalPhaseTone) -> Color {
        switch tone {
        case .work: Color(red: 1, green: 0.7, blue: 0.66)
        case .ending: Color(red: 1, green: 0.85, blue: 0.5)
        case .rest: Color(red: 0.62, green: 0.95, blue: 0.77)
        case .easy: Color(red: 0.7, green: 0.82, blue: 1)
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
