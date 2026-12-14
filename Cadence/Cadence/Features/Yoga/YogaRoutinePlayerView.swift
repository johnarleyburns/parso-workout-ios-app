import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Wall-clock yoga player. The same runner powers iPhone and Watch, so pause,
/// skip, previous, and finish semantics stay identical.
struct YogaRoutinePlayerView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog
    let onFinish: (() -> Void)?

    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage("yoga.spokenCues") private var spokenCuesEnabled = true

    @State private var runner: YogaRoutineRunner
    @State private var startDate = Date()
    @State private var lastTick = Date()
    @State private var activeSeconds = 0
    @State private var showingSummary = false
    @State private var confirmEnd = false
    @State private var endDialogWasPaused = false
    @State private var didSave = false
    @State private var saveFailed = false
    @State private var showInfo = false
    @State private var voice = YogaVoiceCoach()

    init(plan: YogaRoutinePlan, catalog: YogaCatalog, onFinish: (() -> Void)? = nil) {
        self.plan = plan
        self.catalog = catalog
        self.onFinish = onFinish
        _runner = State(initialValue: YogaRoutineRunner(plan: plan))
    }

    var body: some View {
        Group {
            if showingSummary {
                YogaSessionSummaryView(
                    plan: plan,
                    practiceSeconds: activeSeconds,
                    completedSteps: runner.completedSteps,
                    onDone: finishAndReturnHome)
            } else {
                playerContent
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if !showingSummary {
                ToolbarItem(placement: .topBarLeading) {
                    CadenceToolbarIconButton(
                        systemImage: spokenCuesEnabled ? "speaker.wave.2" : "speaker.slash",
                        label: spokenCuesEnabled
                            ? LocalizedStringKey("Audible") : LocalizedStringKey("Silenced"),
                        accessibilityIdentifier: "yoga.spokenCues") {
                            spokenCuesEnabled.toggle()
                            if spokenCuesEnabled {
                                speakCurrentPose()
                            } else {
                                voice.stop()
                            }
                        }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel(Text("Info"))
                    .accessibilityIdentifier("yoga.poseInfo")
                }
            }
        }
        .confirmationDialog("End session?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End session", role: .destructive) { finishSession() }
            Button("Resume", role: .cancel) { resumeAfterEndPrompt() }
        }
        .alert("Session could not be saved", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your practice stays on this screen. Try finishing again.")
        }
        .sheet(isPresented: $showInfo) {
            if let step = runner.currentStep {
                YogaPoseInfoView(step: step, plan: plan, catalog: catalog, locale: locale)
            }
        }
        .task { await runClock() }
        .onAppear { speakCurrentPose() }
        .onChange(of: runner.stepIndex) { _, _ in
            speakCurrentPose()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                lastTick = Date()
                reconcile()
            } else {
                reconcile()
            }
        }
        .onDisappear {
            voice.stop()
            if !didSave && !showingSummary {
                // Leaving via the navigation stack must still keep the partial
                // practice and release the audio session.
                finishSession()
            }
        }
    }

    private var playerContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                timerCard
                if let step = runner.currentStep {
                    currentAsana(step)
                }
                if let next = runner.nextStep {
                    nextPose(next)
                }
            }
            .padding(.horizontal)
            .padding(.top, 12)
            .padding(.bottom, 12)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            controls
                .padding(.horizontal, 22)
                .padding(.bottom, 8)
        }
    }

    private var timerCard: some View {
        VStack(spacing: 12) {
            CadenceMetricText(text: timeText(runner.remainingSeconds))
                .contentTransition(.numericText())
                .accessibilityLabel(Text("Time remaining"))
                .accessibilityValue(Text(verbatim: timeText(runner.remainingSeconds)))
            ProgressView(value: runner.progress)
                .tint(.purple)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .background(.background.secondary,
                    in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func currentAsana(_ step: YogaRoutinePlan.Step) -> some View {
        VStack(spacing: 12) {
            YogaPhotoView(media: step.pose.media, height: CGFloat(LayoutMetrics.artworkHeroHeight))
            VStack(spacing: 6) {
                Text(step.pose.text(for: locale.identifier).name)
                    .font(CadenceType.bodySemibold)
                    .multilineTextAlignment(.center)
                if !step.pose.sanskritName.isEmpty {
                    Text(step.pose.sanskritName)
                        .font(CadenceType.body)
                        .italic()
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 10) {
                    if !step.section.isEmpty {
                        Text(step.section)
                    }
                    if step.side != "none", !step.side.isEmpty {
                        Text(step.side.capitalized)
                    }
                }
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func nextPose(_ next: YogaRoutinePlan.Step) -> some View {
        HStack(spacing: 10) {
            Text("Next pose")
                .font(CadenceType.captionSemibold)
                .foregroundStyle(.secondary)
            Text(next.pose.text(for: locale.identifier).name)
                .font(CadenceType.bodySemibold)
            Spacer(minLength: 0)
            Text("\(next.holdSeconds) sec")
                .font(CadenceType.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var controls: some View {
        HStack(spacing: 12) {
            controlButton("Previous", systemImage: "backward.fill") {
                runner.goBack()
                lastTick = Date()
            }
            .disabled(runner.stepIndex == 0)

            Button {
                Haptics.selection()
                runner.togglePause()
                lastTick = Date()
            } label: {
                Image(systemName: runner.isPaused ? "play.fill" : "pause.fill")
                    .font(CadenceType.body)
                    .frame(width: 52, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(runner.isPaused ? LocalizedStringKey("Resume") : LocalizedStringKey("Pause")))

            controlButton("Next", systemImage: "forward.fill") {
                let wasPaused = runner.isPaused
                if wasPaused { runner.resume() }
                runner.advance()
                if wasPaused { runner.pause() }
                lastTick = Date()
                if runner.isFinished { finishSession() }
            }

            Button {
                endDialogWasPaused = runner.isPaused
                if !runner.isPaused {
                    runner.pause()
                }
                lastTick = Date()
                confirmEnd = true
            } label: {
                Text("End")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.red)
                    .frame(minWidth: 42, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("yoga.end")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .cadenceGlass(in: Capsule(), tint: .black.opacity(0.08))
        .shadow(color: .black.opacity(0.14), radius: 16, y: 8)
    }

    private func controlButton(_ title: LocalizedStringKey,
                               systemImage: String,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(CadenceType.body)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }

    private func runClock() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !Task.isCancelled else { return }
            if !runner.isFinished && !showingSummary {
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
        runner.pause()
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
            source: .iphone,
            isLogged: true)
        do {
            try MindfulnessSessionStore.save(session, in: context)
            didSave = true
            activeSeconds = elapsed
            voice.stop()
            showingSummary = true
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        } catch {
            saveFailed = true
        }
    }

    private func finishAndReturnHome() {
        voice.stop()
        if let onFinish {
            onFinish()
        } else {
            dismiss()
        }
    }

    private func resumeAfterEndPrompt() {
        if !endDialogWasPaused {
            runner.resume()
        }
        lastTick = Date()
    }

    private func speakCurrentPose() {
        guard spokenCuesEnabled, !showingSummary, let step = runner.currentStep else { return }
        voice.speak(step.pose.text(for: locale.identifier).name)
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
