import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 069–072 — active yoga session. Swipe right to
/// the pause/resume summary face, or use the floating bottom controls to view
/// asana info or advance to the next pose.
struct WatchYogaRoutinePlayerView: View {
    private enum Page: Hashable { case summary, pose }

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
    @State private var page: Page = .pose
    @State private var infoPose: YogaPose?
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
        _page = State(initialValue: initialPaused ? .summary : .pose)
    }

    var body: some View {
        Group {
            if showingSummary {
                WatchYogaSummaryView(
                    plan: plan,
                    practiceSeconds: activeSeconds,
                    completedSteps: runner.completedSteps,
                    onDone: returnFromSummary)
            } else {
                pager
            }
        }
        .watchScreenTitle(navigationTitleText, showsBack: showingSummary)
        .navigationBarBackButtonHidden(!showingSummary)
        .confirmationDialog("End practice?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End practice", role: .destructive) { finishSession() }
            Button("Resume", role: .cancel) { resumeAfterMenu() }
        }
        .sheet(item: $infoPose) { pose in
            NavigationStack { WatchYogaPoseGuideView(pose: pose) }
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

    private var pager: some View {
        TabView(selection: $page) {
            pauseSummaryPage
                .tag(Page.summary)
            activePosePage
                .tag(Page.pose)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .watchPageIndex(current: page == .summary ? 0 : 1, count: 2)
        .environment(\.watchPagePosition,
                     WatchPagePosition(current: page == .summary ? 0 : 1, count: 2))
    }

    private var pauseSummaryPage: some View {
        WatchYogaPauseSummaryView(
            runner: runner,
            remainingText: timeText(runner.remainingSeconds),
            locale: locale,
            onPause: {
                runner.pause()
                lastTick = Date()
            },
            onResume: {
                runner.resume()
                lastTick = Date()
                page = .pose
            },
            onAddThirty: { runner.addTime(30) },
            onBack: {
                runner.goBack()
                lastTick = Date()
            },
            onEnd: { confirmEnd = true })
    }

    private var activePosePage: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let step = runner.currentStep {
                    WatchYogaMediaView(media: step.pose.media, contentMode: .fit, cornerRadius: 10)
                        .frame(maxWidth: .infinity)
                        .frame(height: 80)
                        .padding(.horizontal, 12)
                    poseNames(step)
                    WatchMetricText(text: timeText(runner.remainingSeconds), baseSize: 28)
                        .contentTransition(.numericText())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Time remaining"))
                        .accessibilityValue(Text(timeText(runner.remainingSeconds)))
                    WatchLinearProgressBar(progress: runner.progress, tint: WatchTone.yoga)
                        .padding(.horizontal, 4)
                    statusLine(step)
                    cueBlock(step)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 4)
            .padding(.bottom, 48)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            HStack {
                WatchYogaFloatingButton(
                    systemImage: "info.circle",
                    accessibilityLabel: Text("Exercise info"),
                    identifier: "watchYoga.info") {
                        if let step = runner.currentStep { infoPose = step.pose }
                    }
                Spacer(minLength: 0)
                WatchYogaFloatingButton(
                    systemImage: "chevron.forward.2",
                    accessibilityLabel: Text("Next pose"),
                    identifier: "watchYoga.next") {
                        advancePose()
                    }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 14)
        }
    }

    private func poseNames(_ step: YogaRoutinePlan.Step) -> some View {
        VStack(spacing: 1) {
            Text(step.pose.text(for: locale.identifier).name)
                .watchBodyBold()
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.center)
            if !step.pose.sanskritName.isEmpty {
                Text(step.pose.sanskritName)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .multilineTextAlignment(.center)
            }
        }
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

    private func advancePose() {
        runner.advance()
        lastTick = Date()
        if runner.isFinished { finishSession() }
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

    private func returnFromSummary() {
        if let onDone { onDone() } else { returnToHome() }
    }

    private func resumeAfterMenu() {
        if runner.isPaused {
            runner.resume()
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
