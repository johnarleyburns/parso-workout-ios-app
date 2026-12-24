import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// Wall-clock yoga player redesigned for SPEC §4.12 `YogaPose`: photo, pose
/// name + side, big violet countdown, floating back/pause/skip buttons, with voice cues,
/// info, End session, and Next pose preserved behind the "…" menu.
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
        .toolbar(.hidden, for: .navigationBar)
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
                finishSession()
            }
        }
    }

    private var playerContent: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    topBar
                    progressSegments
                    if let step = runner.currentStep {
                        poseCard(step)
                    }
                    timer
                    if let next = runner.nextStep {
                        nextPose(next)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            transportControls
        }
    }

    private var topBar: some View {
        HStack {
            CadenceCircleButton(systemImage: "chevron.down", label: "End session",
                                accessibilityIdentifier: "yoga.end") {
                endWithPrompt()
            }
            Spacer(minLength: 0)
            Menu {
                Button {
                    spokenCuesEnabled.toggle()
                    if spokenCuesEnabled {
                        speakCurrentPose()
                    } else {
                        voice.stop()
                    }
                } label: {
                    Label(spokenCuesEnabled ? "Voice cues on" : "Voice cues off",
                          systemImage: spokenCuesEnabled ? "speaker.wave.2" : "speaker.slash")
                }
                .accessibilityIdentifier("yoga.spokenCues")
                Button {
                    showInfo = true
                } label: {
                    Label("Info", systemImage: "info.circle")
                }
                .accessibilityIdentifier("yoga.poseInfo")
                Button(role: .destructive) {
                    endWithPrompt()
                } label: {
                    Label("End session", systemImage: "stop.fill")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityHidden(true)
                    .frame(width: CadenceTheme.circleButtonDiameter,
                           height: CadenceTheme.circleButtonDiameter)
                    .background(CadenceTheme.card, in: Circle())
                    .contentShape(Circle())
            }
            .cadenceStableMenu()
            .accessibilityLabel(Text("More"))
            .accessibilityIdentifier("yoga.more")
        }
    }

    private var progressSegments: some View {
        let count = max(1, plan.steps.count)
        return HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index <= runner.stepIndex ? CadenceTheme.yoga : CadenceTheme.elevated)
                    .frame(height: 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Pose \(runner.stepIndex + 1) of \(count)"))
    }

    private func poseCard(_ step: YogaRoutinePlan.Step) -> some View {
        let display = RedesignYogaPresenter.poseDisplay(
            step: step, remainingSeconds: runner.remainingSeconds, nextStep: runner.nextStep,
            progress: runner.progress, isPaused: runner.isPaused, locale: locale)
        return VStack(spacing: 10) {
            YogaPhotoView(media: step.pose.media,
                          height: min(CGFloat(LayoutMetrics.artworkHeroHeight), 280))
                .padding(12)
                .frame(maxWidth: .infinity)
                .background(CadenceTheme.yoga.opacity(0.16),
                            in: RoundedRectangle(cornerRadius: CadenceTheme.heroRadius,
                                                 style: .continuous))
            Text(verbatim: display.name)
                .cadenceFont(.title)
                .foregroundStyle(CadenceTheme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let side = display.sideLabel {
                Text(verbatim: side)
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var timer: some View {
        CadenceMetricText(text: timeText(runner.remainingSeconds), weight: .heavy)
            .foregroundStyle(CadenceTheme.yoga)
            .contentTransition(.numericText())
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text("Time remaining"))
            .accessibilityValue(Text(verbatim: timeText(runner.remainingSeconds)))
            .accessibilityIdentifier("yoga.remaining")
    }

    /// Three equal floating glass buttons: back, pause or play, skip.
    private var transportControls: some View {
        HStack(spacing: CadenceTheme.rowGap) {
            transportButton("backward.fill", label: "Back", identifier: "yoga.back",
                            disabled: runner.stepIndex == 0) {
                runner.goBack()
                lastTick = Date()
            }
            transportButton(runner.isPaused ? "play.fill" : "pause.fill",
                            label: runner.isPaused ? "Resume" : "Pause",
                            identifier: "yoga.pause") {
                Haptics.selection()
                runner.togglePause()
                lastTick = Date()
            }
            transportButton("forward.fill", label: "Skip", identifier: "yoga.skip") {
                let wasPaused = runner.isPaused
                if wasPaused { runner.resume() }
                runner.advance()
                if wasPaused { runner.pause() }
                lastTick = Date()
                if runner.isFinished { finishSession() }
            }
        }
        .frame(maxWidth: 680)
        .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        .padding(.vertical, CadenceTheme.bottomBarVerticalPadding)
    }

    private func transportButton(_ systemImage: String, label: LocalizedStringKey, identifier: String,
                                 disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .cadenceFont(.title)
                .foregroundStyle(disabled ? CadenceTheme.textTertiary : CadenceTheme.textPrimary)
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.primaryButtonHeight)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .cadenceGlassBackground(in: Capsule(), interactive: !disabled,
                                fallback: AnyShapeStyle(CadenceTheme.card))
        .disabled(disabled)
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier(identifier)
    }

    private func nextPose(_ next: YogaRoutinePlan.Step) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Next pose")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
            HStack(spacing: 8) {
                Text(verbatim: next.pose.text(for: locale.identifier).name)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                Text(verbatim: "\(next.holdSeconds) sec")
                    .cadenceFont(.captionMonospaced)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CadenceTheme.cardInset)
        .padding(.vertical, 10)
        .background(CadenceTheme.card,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                         style: .continuous))
        .accessibilityIdentifier("yoga.nextPose")
    }

    private func endWithPrompt() {
        endDialogWasPaused = runner.isPaused
        if !runner.isPaused {
            runner.pause()
        }
        lastTick = Date()
        confirmEnd = true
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
