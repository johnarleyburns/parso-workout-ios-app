import SwiftUI
import SwiftData
import CadenceCore

/// Wall-clock yoga player. The same runner powers iPhone and Watch, so pause,
/// skip, previous, and finish semantics stay identical.
struct YogaRoutinePlayerView: View {
    let plan: YogaRoutinePlan

    @Environment(\.locale) private var locale
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var runner: YogaRoutineRunner
    @State private var startDate = Date()
    @State private var lastTick = Date()
    @State private var activeSeconds = 0
    @State private var showingSummary = false
    @State private var confirmEnd = false
    @State private var didSave = false
    @State private var saveFailed = false

    init(plan: YogaRoutinePlan) {
        self.plan = plan
        _runner = State(initialValue: YogaRoutineRunner(plan: plan))
    }

    var body: some View {
        Group {
            if showingSummary {
                YogaSessionSummaryView(
                    plan: plan,
                    practiceSeconds: activeSeconds,
                    completedSteps: runner.completedSteps,
                    onDone: { dismiss() })
            } else {
                playerContent
            }
        }
        .navigationBarBackButtonHidden(!showingSummary)
        .toolbar {
            if !showingSummary {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("End") { confirmEnd = true }
                        .accessibilityIdentifier("mindfulness.end")
                }
            }
        }
        .confirmationDialog("End session?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End session", role: .destructive) { finishSession() }
            Button("Resume", role: .cancel) { resumeAfterMenu() }
        }
        .alert("Session could not be saved", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your practice stays on this screen. Try finishing again.")
        }
        .task { await runClock() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                lastTick = Date()
                reconcile()
            } else {
                reconcile()
            }
        }
        .onDisappear {
            if !didSave && !showingSummary {
                // Leaving via the navigation stack must still end the
                // HealthKit/audio state and keep the partial practice.
                finishSession()
            }
        }
    }

    private var playerContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                timerCard
                if let step = runner.currentStep {
                    YogaPhotoView(media: step.pose.media, height: 220)
                    poseText(step)
                    if let next = runner.nextStep {
                        nextPose(next)
                    }
                }
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            controls
        }
    }

    private var timerCard: some View {
        VStack(spacing: 8) {
            Text(verbatim: timeText(runner.remainingSeconds))
                .font(.system(size: 54, weight: .bold, design: .rounded).monospacedDigit())
                .contentTransition(.numericText())
                .accessibilityLabel(Text("Time remaining"))
                .accessibilityValue(Text(verbatim: timeText(runner.remainingSeconds)))
            ProgressView(value: runner.progress)
                .tint(.accentColor)
            if let step = runner.currentStep {
                Text(step.pose.text(for: locale.identifier).name)
                    .font(.title3.bold())
                if !step.pose.sanskritName.isEmpty {
                    Text(step.pose.sanskritName)
                        .font(.subheadline)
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
                    if !step.cue.isEmpty {
                        Text(step.cue)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func poseText(_ step: YogaRoutinePlan.Step) -> some View {
        let text = step.pose.text(for: locale.identifier)
        return VStack(alignment: .leading, spacing: 10) {
            if !text.instructions.isEmpty {
                Text(text.instructions)
                    .font(.body)
            }
            if !text.breathCue.isEmpty {
                Label(text.breathCue, systemImage: "wind")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if !text.cues.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Alignment cues").font(.caption.weight(.bold))
                    ForEach(text.cues, id: \.self) { cue in
                        Text(verbatim: "• \(cue)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !text.modifications.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Modifications").font(.caption.weight(.bold))
                    ForEach(text.modifications, id: \.self) { modification in
                        Text(verbatim: "• \(modification)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if !text.avoidIf.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Avoid if").font(.caption.weight(.bold))
                    ForEach(text.avoidIf, id: \.self) { caution in
                        Text(verbatim: "• \(caution)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func nextPose(_ next: YogaRoutinePlan.Step) -> some View {
        HStack(spacing: 10) {
            Text("Next pose")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(next.pose.text(for: locale.identifier).name)
                .font(.subheadline.weight(.semibold))
            Spacer(minLength: 0)
            Text("\(next.holdSeconds) sec")
                .font(.caption.monospacedDigit())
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
                    .font(.title3)
                    .frame(width: 54, height: 44)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(Text(runner.isPaused ? LocalizedStringKey("Resume") : LocalizedStringKey("Pause")))

            controlButton("Next", systemImage: "forward.fill") {
                let wasPaused = runner.isPaused
                if wasPaused { runner.resume() }
                runner.advance()
                if wasPaused { runner.pause() }
                lastTick = Date()
                if runner.isFinished { finishSession() }
            }

            Menu {
                Button("Add 30 seconds") {
                    runner.addTime(30)
                }
                Button("Skip pose") {
                    runner.advance()
                    lastTick = Date()
                    if runner.isFinished { finishSession() }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(Text("More"))
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func controlButton(_ title: LocalizedStringKey,
                               systemImage: String,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(Text(title))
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
            source: .iphone,
            isLogged: true)
        do {
            try MindfulnessSessionStore.save(session, in: context)
            didSave = true
            activeSeconds = elapsed
            showingSummary = true
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        } catch {
            saveFailed = true
        }
    }

    private func resumeAfterMenu() {
        if runner.isPaused {
            runner.togglePause()
        }
        lastTick = Date()
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
