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
        .onChange(of: showInfo) { _, presented in
            if presented && !runner.isPaused {
                runner.pause()
                lastTick = Date()
            }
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
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    if let step = runner.currentStep {
                        currentAsana(step)
                    }
                    timerCard
                    if let next = runner.nextStep {
                        nextPose(next)
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            CadenceBottomBar {
                controls
            }
        }
    }

    private var timerCard: some View {
        VStack(spacing: 12) {
            CadenceMetricText(text: timeText(runner.remainingSeconds))
                .contentTransition(.numericText())
                .accessibilityLabel(Text("Time remaining"))
                .accessibilityValue(Text(verbatim: timeText(runner.remainingSeconds)))
            ProgressView(value: runner.progress)
                .tint(CadenceTheme.yoga)
        }
        .frame(maxWidth: .infinity)
        .cadenceCard()
    }

    private func currentAsana(_ step: YogaRoutinePlan.Step) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            YogaPhotoView(media: step.pose.media,
                          height: min(CGFloat(LayoutMetrics.artworkHeroHeight), 280))
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(step.pose.text(for: locale.identifier).name)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if !step.pose.sanskritName.isEmpty {
                    Text(step.pose.sanskritName)
                        .cadenceFont(.body)
                        .italic()
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                    if !step.section.isEmpty {
                        Text(step.section)
                    }
                    if step.side != "none", !step.side.isEmpty {
                        Text(step.side.capitalized)
                    }
                }
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                if !step.cue.isEmpty {
                    Text(step.cue)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
    }

    private func nextPose(_ next: YogaRoutinePlan.Step) -> some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            Text("Next pose")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            CadenceFlowLayout(spacing: 8) {
                Text(next.pose.text(for: locale.identifier).name)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text("\(next.holdSeconds) sec")
                    .cadenceFont(.captionMonospaced)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard(inset: 12)
    }

    private var controls: some View {
        CadenceFlowLayout(spacing: 12) {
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
                    .cadenceFont(.body)
                    .frame(minWidth: 48, minHeight: 48)
                    .background(CadenceTheme.raisedSurface, in: Circle())
                    .contentShape(Circle())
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
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.destructive)
                    .frame(minWidth: CadenceTheme.hitTarget,
                           minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("yoga.end")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func controlButton(_ title: LocalizedStringKey,
                               systemImage: String,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .cadenceFont(.body)
                .frame(minWidth: CadenceTheme.hitTarget,
                       minHeight: CadenceTheme.hitTarget)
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
