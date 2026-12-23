import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 069–072 — active yoga session. Swipe right to
/// the pause/resume summary face; active pose details sit below the timer and
/// scroll with the page.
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
    @State private var confirmEnd = false
    @State private var didSave = false
    @State private var showingPoseList = false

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
                    onDone: returnFromSummary,
                    showsTitle: false)
                .watchScreenTitle("Complete", showsBack: false)
            } else {
                pager
                    .watchScreenTitle(alwaysTicker: navigationTitleText)
            }
        }
        .navigationBarBackButtonHidden(true)
        .sheet(isPresented: $showingPoseList) {
            NavigationStack {
                WatchYogaPoseListView(plan: plan,
                                      currentStepIndex: runner.stepIndex,
                                      locale: locale) { index in
                    runner.jump(to: index)
                    lastTick = Date()
                    showingPoseList = false
                    if runner.isFinished {
                        finishSession()
                    } else {
                        page = .pose
                    }
                }
            }
        }
        .confirmationDialog("End practice?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End practice", role: .destructive) { finishSession() }
            Button("Resume", role: .cancel) { resumeAfterMenu() }
        }
        .task(id: showingSummary) {
            guard !showingSummary else { return }
            await runClock()
        }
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
            onSkipPose: {
                runner.advance()
                lastTick = Date()
                if runner.isFinished {
                    finishSession()
                } else {
                    page = .pose
                }
            },
            onListPoses: { showingPoseList = true },
            onEnd: { confirmEnd = true })
    }

    private var activePosePage: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let step = runner.currentStep {
                    WatchYogaMediaView(media: step.pose.media, contentMode: .fit, cornerRadius: 10)
                        .frame(maxWidth: .infinity)
                        .frame(height: 76)
                        .padding(.horizontal, 12)
                        .padding(.top, -6)
                        .padding(.bottom, -2)
                    WatchMetricText(text: timeText(runner.remainingSeconds),
                                    baseSize: 24, minBaseSize: 20)
                        .contentTransition(.numericText())
                        .padding(.top, -2)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Time remaining"))
                        .accessibilityValue(Text(timeText(runner.remainingSeconds)))
                    WatchLinearProgressBar(progress: runner.progress, tint: WatchTone.yoga)
                        .padding(.horizontal, 4)
                        .padding(.top, 1)
                    statusLine(step)
                    cueBlock(step)
                    WatchYogaPoseTextSections(pose: step.pose)
                        .padding(.top, 2)
                        .accessibilityIdentifier("watchYoga.active.details")
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 0)
            .padding(.bottom, 12)
        }
        .contentMargins(.top, 0, for: .scrollContent)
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
        while !Task.isCancelled && !showingSummary && !didSave {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled, !showingSummary, !didSave else { return }
            if !runner.isFinished {
                reconcile()
            }
        }
    }

    private func reconcile() {
        guard !showingSummary, !didSave, !runner.isPaused, !runner.isFinished else {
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
        if !runner.isFinished { runner.pause() }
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


/// Full list of the active routine's poses, opened by the Yoga summary
/// face's List poses button. Tapping a pose jumps back to it.
private struct WatchYogaPoseListView: View {
    let plan: YogaRoutinePlan
    let currentStepIndex: Int
    let locale: Locale
    let onSelect: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(Array(plan.steps.enumerated()), id: \.element.id) { index, step in
                Button {
                    WatchHaptics.tap()
                    onSelect(index)
                } label: {
                    HStack(spacing: 6) {
                        Text(verbatim: "\(index + 1)")
                            .monospacedDigit()
                            .foregroundStyle(index == currentStepIndex ? WatchTone.yoga : WatchTone.secondary)
                        Text(step.pose.text(for: locale.identifier).name)
                            .watchBodySemibold()
                            .foregroundStyle(WatchTone.primary)
                        Spacer(minLength: 4)
                        if index == currentStepIndex {
                            Image(systemName: "checkmark")
                                .foregroundStyle(WatchTone.yoga)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.poseList.\(index)")
            }
            Button {
                WatchHaptics.tap()
                dismiss()
            } label: {
                Text("Done")
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(WatchPillStyle(kind: .primary))
            .listRowBackground(Color.clear)
            .accessibilityIdentifier("watchYoga.poseList.done")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("List poses", showsBack: false)
    }
}
