import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Active yoga session on the Watch. The HealthKit workout keeps the app alive
/// wrist-down, and the runner reconciles wall-clock time when it returns.
struct WatchYogaRoutinePlayerView: View {
    let plan: YogaRoutinePlan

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
    @State private var confirmEnd = false
    @State private var didSave = false

    init(plan: YogaRoutinePlan) {
        self.plan = plan
        _runner = State(initialValue: YogaRoutineRunner(plan: plan))
    }

    var body: some View {
        Group {
            if showingSummary {
                WatchYogaSummaryView(
                    plan: plan,
                    practiceSeconds: activeSeconds,
                    completedSteps: runner.completedSteps,
                    onDone: returnToHome)
            } else {
                content
            }
        }
        .navigationBarBackButtonHidden(!showingSummary)
        .confirmationDialog("End session?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End session", role: .destructive) { finishSession() }
            Button("Resume", role: .cancel) { resumeAfterMenu() }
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

    private var content: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let step = runner.currentStep {
                    Text(step.pose.text(for: locale.identifier).name)
                        .font(WatchType.title)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if !step.pose.sanskritName.isEmpty {
                        Text(step.pose.sanskritName)
                            .font(WatchType.caption)
                            .italic()
                            .foregroundStyle(WatchTone.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                WatchFittedMetric(text: timeText(runner.remainingSeconds))
                    .contentTransition(.numericText())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Time remaining"))
                    .accessibilityValue(Text(timeText(runner.remainingSeconds)))
                ProgressView(value: runner.progress)
                    .tint(WatchTone.yoga)
                if let step = runner.currentStep {
                    HStack(spacing: 6) {
                        if step.side != "none", !step.side.isEmpty {
                            Text(sideLabel(step.side))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !step.cue.isEmpty {
                            Text(step.cue)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.secondary)
                    .multilineTextAlignment(.center)
                    if let next = runner.nextStep, !runner.isFinished {
                        Text("Next pose: \(next.pose.text(for: locale.identifier).name)")
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                HStack(spacing: 8) {
                    Button {
                        WatchHaptics.tap()
                        runner.togglePause()
                        lastTick = Date()
                    } label: {
                        Image(systemName: runner.isPaused ? "play.fill" : "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityLabel(Text(runner.isPaused ? LocalizedStringKey("Resume") : LocalizedStringKey("Pause")))
                    Button("End") { confirmEnd = true }
                        .buttonStyle(WatchPillStyle(kind: .destructive))
                }
                HStack(spacing: 8) {
                    Button("+30s") { runner.addTime(30) }
                        .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                    Button("Skip") {
                        runner.advance()
                        lastTick = Date()
                        if runner.isFinished { finishSession() }
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                }
                Button("Back") {
                    runner.goBack()
                    lastTick = Date()
                }
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                .disabled(runner.stepIndex == 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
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

    private func resumeAfterMenu() {
        if runner.isPaused {
            runner.togglePause()
        }
        lastTick = Date()
    }


    private func sideLabel(_ raw: String) -> String {
        switch raw.lowercased() {
        case "left": return String(localized: "Left")
        case "right": return String(localized: "Right")
        case "both": return String(localized: "Both")
        default: return raw
        }
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
