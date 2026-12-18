import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 069–072 — active yoga session. The photo, timer,
/// progress and next pose stay at the top; the cue and controls follow below
/// the fold. Tapping the photo pauses the hold while the pose guide is open.
struct WatchYogaRoutinePlayerView: View {
    let plan: YogaRoutinePlan
    var onDone: (() -> Void)? = nil

    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @Environment(\.watchReturnToHome) private var returnToHome

    @State private var runner: YogaRoutineRunner
    @State private var startDate = Date()
    @State private var lastTick = Date()
    @State private var activeSeconds = 0
    @State private var showingSummary = false
    @State private var showingGuide = false
    @State private var confirmEnd = false
    @State private var didSave = false

    init(plan: YogaRoutinePlan, initialStepIndex: Int = 0, initialPaused: Bool = false,
         initialRemaining: Int? = nil, onDone: (() -> Void)? = nil) {
        self.plan = plan
        self.onDone = onDone
        var initial = YogaRoutineRunner(plan: plan)
        for _ in 0..<max(0, initialStepIndex) { initial.advance() }
        if let initialRemaining, initialRemaining < initial.remainingSeconds {
            initial.tick(by: initial.remainingSeconds - max(0, initialRemaining))
        }
        if initialPaused { initial.pause() }
        _runner = State(initialValue: initial)
    }

    var body: some View {
        Group {
            if showingSummary {
                WatchYogaSummaryView(
                    plan: plan,
                    practiceSeconds: activeSeconds,
                    completedSteps: runner.completedSteps,
                    onDone: returnFromSummary)
            } else if runner.isPaused {
                pausedContent
            } else {
                runningContent
            }
        }
        .watchScreenTitle(navigationTitleText, showsBack: showingSummary)
        .navigationBarBackButtonHidden(!showingSummary)
        .confirmationDialog("End practice?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End practice", role: .destructive) { finishSession() }
            Button("Resume", role: .cancel) { resumeAfterMenu() }
        }
        .navigationDestination(isPresented: $showingGuide) {
            if let step = runner.currentStep {
                WatchYogaPoseGuideView(
                    pose: step.pose,
                    pausedRemaining: runner.remainingSeconds,
                    onResume: resumeAfterGuide)
            }
        }
        .task { await runClock() }
        .onAppear { beginSession() }
        .onDisappear {
            if !didSave && !showingSummary {
                watchManager.finishCardioSession(save: false)
            }
        }
        .ownsWatchWorkoutSession()
    }

    private var navigationTitleText: String {
        if showingSummary { return String(localized: "Complete") }
        if runner.isPaused { return String(localized: "Paused") }
        if let step = runner.currentStep {
            return step.pose.text(for: locale.identifier).name
        }
        return String(localized: "Yoga")
    }

    private var runningContent: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let step = runner.currentStep {
                    Button {
                        openGuide()
                    } label: {
                        WatchYogaMediaView(media: step.pose.media, contentMode: .fit, cornerRadius: 10)
                            .frame(maxWidth: .infinity)
                            .frame(height: 92)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Open pose guide"))
                    .accessibilityHint(Text("Pauses the timer while the guide is open"))
                    .accessibilityIdentifier("watchYoga.photo")
                    .padding(.horizontal, 12)

                    WatchMetricText(text: timeText(runner.remainingSeconds), baseSize: 42)
                        .contentTransition(.numericText())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Time remaining"))
                        .accessibilityValue(Text(timeText(runner.remainingSeconds)))
                    WatchLinearProgressBar(progress: runner.progress, tint: WatchTone.yoga)
                        .padding(.horizontal, 4)
                    statusLine(step)
                    cueBlock(step)
                }
                controls
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private func statusLine(_ step: YogaRoutinePlan.Step) -> some View {
        if let next = runner.nextStep, !runner.isFinished {
            WatchConceptNextPoseView(name: next.pose.text(for: locale.identifier).name)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("watchYoga.nextPose")
        } else {
            Text("Final pose · \(runner.stepIndex + 1)/\(plan.steps.count)")
                .watchBodyBold()
                .foregroundStyle(WatchTone.yoga)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("watchYoga.finalPose")
        }
    }

    @ViewBuilder
    private func cueBlock(_ step: YogaRoutinePlan.Step) -> some View {
        VStack(spacing: 2) {
            let side = sideLabel(step.side)
            if !side.isEmpty {
                WatchConceptCaptionText(text: side, color: WatchTone.yoga)
            }
            if !step.cue.isEmpty {
                WatchConceptBodyText(text: step.cue)
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding(.top, 2)
    }

    private var controls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    WatchHaptics.tap()
                    runner.togglePause()
                    lastTick = Date()
                } label: {
                    Text("Pause")
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .accessibilityLabel(Text("Pause"))
                .accessibilityIdentifier("watchYoga.pause")
                Button {
                    WatchHaptics.tap()
                    confirmEnd = true
                } label: {
                    Text("End practice")
                }
                .buttonStyle(WatchPillStyle(kind: .destructive))
                .accessibilityIdentifier("watchYoga.end")
            }
            HStack(spacing: 6) {
                Button("+30s") {
                    WatchHaptics.tap()
                    runner.addTime(30)
                }
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                Button("Skip") {
                    WatchHaptics.tap()
                    runner.advance()
                    lastTick = Date()
                    if runner.isFinished { finishSession() }
                }
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                Button("Back") {
                    WatchHaptics.tap()
                    runner.goBack()
                    lastTick = Date()
                }
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                .disabled(runner.stepIndex == 0)
            }
        }
        .padding(.top, 4)
    }

    private var pausedContent: some View {
        ScrollView {
            VStack(spacing: 8) {
                if let step = runner.currentStep {
                    WatchTitleSubtitleCard(
                        title: step.pose.text(for: locale.identifier).name,
                        subtitle: "\(timeText(runner.remainingSeconds)) \(String(localized: "left"))")
                        .accessibilityIdentifier("watchYoga.paused.pose")
                }
                Button {
                    WatchHaptics.tap()
                    resumeAfterMenu()
                } label: {
                    Text("Resume")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .handGestureShortcut(.primaryAction)
                .accessibilityIdentifier("watchYoga.resume")

                Button {
                    WatchHaptics.tap()
                    confirmEnd = true
                } label: {
                    Text("End practice")
                        .watchBodyBold()
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(WatchTone.surface))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.paused.end")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func beginSession() {
        guard !didSave else { return }
        watchManager.resetSavedSummary()
        watchManager.beginCardioWorkout(
            type: "yoga",
            spec: WorkoutConfigurationSpec(for: "yoga"),
            trackInactivity: false)
        watchManager.startHeartRatePolling()
        WatchTripleCue.play(soundsEnabled: watchSettings.workoutSounds,
                            spokenCuesEnabled: watchSettings.spokenCues)
    }

    private func runClock() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            if !runner.isFinished {
                reconcile()
            }
        }
    }

    private func reconcile() {
        guard !runner.isPaused, !runner.isFinished else {
            lastTick = Date()
            return
        }
        let now = Date()
        let gap = max(0, Int(now.timeIntervalSince(lastTick)))
        lastTick = now
        guard gap > 0 else { return }
        let before = runner.remainingTotalSeconds
        runner.tick(by: gap)
        activeSeconds += max(0, before - runner.remainingTotalSeconds)
        if runner.isFinished {
            finishSession()
        }
    }

    private func openGuide() {
        WatchHaptics.tap()
        runner.pause()
        lastTick = Date()
        showingGuide = true
    }

    private func resumeAfterGuide() {
        if runner.isPaused { runner.togglePause() }
        lastTick = Date()
    }

    private func finishSession() {
        guard !didSave else {
            showingSummary = true
            return
        }
        let elapsed = max(activeSeconds, max(1, plan.plannedDurationSeconds - runner.remainingTotalSeconds))
        let session = MindfulnessSession(
            kind: .yoga,
            start: startDate,
            endedAt: Date(),
            plannedDurationSeconds: plan.plannedDurationSeconds,
            practiceSeconds: Double(elapsed),
            routineID: plan.id,
            routineTitle: plan.title,
            completedSteps: runner.completedSteps,
            totalSteps: plan.steps.count,
            source: .watch,
            isLogged: true)
        do {
            try MindfulnessSessionStore.saveIfAbsent(session, in: context)
            didSave = true
            activeSeconds = elapsed
        } catch {
            // Keep the HealthKit workout and let the user see the summary; the
            // local row can be recreated from the watch completion payload.
        }
        WatchMindfulnessSync.shared.enqueue(WatchMindfulnessCompletion(
            id: session.id,
            kind: .yoga,
            start: startDate,
            endedAt: session.endedAt ?? Date(),
            plannedDurationSeconds: plan.plannedDurationSeconds,
            practiceSeconds: Double(elapsed),
            routineID: plan.id,
            routineTitle: plan.title,
            completedSteps: runner.completedSteps,
            totalSteps: plan.steps.count,
            source: .watch,
            isLogged: true,
            updatedAt: session.updatedAt))
        watchManager.finishCardioSession(save: true)
        WatchTripleCue.play(soundsEnabled: watchSettings.workoutSounds,
                            spokenCuesEnabled: watchSettings.spokenCues)
        showingSummary = true
    }

    private func returnFromSummary() {
        if let onDone { onDone() } else { returnToHome() }
    }

    private func resumeAfterMenu() {
        if runner.isPaused {
            runner.togglePause()
        }
        lastTick = Date()
    }

    private func sideLabel(_ side: String) -> String {
        switch side.lowercased() {
        case "left": return String(localized: "Left")
        case "right": return String(localized: "Right")
        case "both", "alternating": return String(localized: "Both")
        case "none", "": return ""
        default: return side.capitalized
        }
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
