import SwiftUI
import WidgetKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 Rest (screens 019 / 020 / 030 / 131): saved result on the
/// left, ring countdown with pulse on the right, a single Edit Last Set button,
/// and one floating green checkmark that advances to the next set.
struct WatchRestView: View {
    @Bindable var bindableModel: WatchStrengthFlowModel
    var model: WatchStrengthFlowModel { bindableModel }

    @Environment(AppSettings.self) private var watchSettings
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @State private var timer: Timer?
    @State private var cues = WatchIntervalCuePlayer()
    @State private var total: Int = 1
    @State private var lastWidgetState: CadenceWatchWidgetState?
    @State private var showingSets = false

    init(model: WatchStrengthFlowModel) { self.bindableModel = model }

    private var remaining: Int { model.restTimer.remaining }
    private var isOver: Bool { !model.restTimer.isRunning && remaining == 0 }
    private var restExercise: Exercise? { model.restExercise }
    private var nextExerciseTitle: String {
        restExercise?.name.localizedExerciseName ?? String(localized: "Workout")
    }
    private var ringFraction: Double {
        isOver ? 1 : Double(remaining) / Double(max(total, remaining, 1))
    }

    var body: some View {
        ScrollView {
            restContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(nextExerciseTitle, showsBack: false)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            floatingAdvanceButton
        }
        .onAppear {
            total = max(1, remaining)
            publishWidgetState()
            reloadWidget()
            timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
                Task { @MainActor in
                    let wasRunning = model.restTimer.isRunning
                    model.restTimer.tick()
                    if model.restTimer.isRunning, (1...3).contains(model.restTimer.remaining) { WatchHaptics.tap() }
                    publishWidgetState()
                    if wasRunning, !model.restTimer.isRunning, model.restTimer.remaining == 0 {
                        if watchSettings.spokenCues {
                            WatchWorkoutVoiceCoach.shared.speak(.restComplete, enabled: true)
                        } else {
                            cues.restComplete(soundsEnabled: watchSettings.workoutSounds)
                            WatchHaptics.success()
                        }
                    }
                }
            }
        }
        .onDisappear {
            timer?.invalidate()
            CadenceWatchWidgetStore.save(CadenceWatchWidgetState(workoutTitle: model.session?.title ?? "Workout"))
            reloadWidget()
            cues.stop()
        }
        .sheet(isPresented: $showingSets) {
            NavigationStack { WatchTodaySetsView(model: model) }
        }
    }

    private var restContent: some View {
        VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 6) {
                savedBlock
                Spacer(minLength: 4)
                restRing
            }
            .padding(.horizontal, 8)
            .accessibilityIdentifier("watchRest.currentLifter")
            if model.plannedRestApplied && !isOver {
                Text("Planned rest")
                    .watchCaption()
                    .foregroundStyle(WatchTone.accent)
                    .accessibilityIdentifier("watchRest.planned")
            }
            Button {
                WatchHaptics.tap()
                showingSets = true
            } label: {
                Text("Edit Last Set")
                    .watchBodyBold()
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(WatchPillStyle(kind: .secondary))
            .accessibilityIdentifier("watchRest.editSet")
            .padding(.horizontal, 8)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.top, 4)
        .padding(.bottom, 64)
    }

    private var savedBlock: some View {
        let hasPartners = model.performerOptions.count > 1
        return VStack(alignment: .leading, spacing: 4) {
            if hasPartners {
                Text("\(model.lastPerformedByName ?? String(localized: "Me")) saved")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .lineLimit(1)
                Text("\(model.currentPerformerName) next")
                    .watchBodyBold()
                    .foregroundStyle(model.currentPerformerIsOwner ? WatchTone.accent : WatchTone.cardio)
                    .lineLimit(1)
            } else {
                Text("Saved")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                Text("Rest")
                    .watchTitle()
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var restRing: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.16), lineWidth: 4)
            Circle()
                .trim(from: 0, to: ringFraction)
                .stroke(ringColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                if isOver {
                    Text("Ready")
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.accent)
                } else if let ends = model.restTimer.endsAt {
                    Text(timerInterval: Date()...max(Date(), ends), countsDown: true)
                        .watchBodyBold()
                        .monospacedDigit()
                        .lineLimit(1)
                } else {
                    Text(format(remaining))
                        .watchBodyBold()
                        .monospacedDigit()
                }
                if !isLuminanceReduced {
                    HStack(spacing: 2) {
                        Image(systemName: "heart.fill")
                            .watchCaption()
                            .foregroundStyle(WatchTone.heart)
                        Text(WorkoutLayoutPolicy.pulseText(watchManager.currentBPM))
                            .watchCaptionSemiboldMonospaced()
                            .foregroundStyle(WatchTone.primary)
                    }
                    .lineLimit(1)
                    .accessibilityLabel(Text("Heart rate \(WorkoutLayoutPolicy.pulseText(watchManager.currentBPM))"))
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(width: 66, height: 66)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watchRest.progress")
    }

    private var ringColor: Color {
        if isOver { return WatchTone.accent }
        return remaining <= 10 ? WatchTone.attention : WatchTone.accent
    }

    /// Single floating confirmation action, matching the set-entry log checkmark.
    private var floatingAdvanceButton: some View {
        HStack {
            Spacer(minLength: 0)
            Button {
                startNext()
            } label: {
                Image(systemName: WatchSetEntryPresentation.logButtonSystemImage)
            }
            .buttonStyle(WatchSetActionButtonStyle(fill: WatchTone.confirmation, foreground: .black))
            .frame(width: 72)
            .handGestureShortcut(.primaryAction)
            .accessibilityLabel(Text("Next set"))
            .accessibilityIdentifier("watchRest.nextSet")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .accessibilityIdentifier("watchRest.floatingAdvance")
    }

    private var nextSetText: String? {
        guard let exercise = model.restExercise else { return nil }
        let load: String
        if SessionViewModel.isBodyweight(exercise), model.currentWeight <= 0.001 {
            load = "BW"
        } else {
            load = "\(model.currentWeightText) \(model.unit.abbreviation)"
        }
        let who = model.performerOptions.count > 1 ? "\(model.currentPerformerName) · " : ""
        return "\(who)\(load) × \(Int(model.currentReps)) · \(exercise.name)"
    }

    private func startNext() {
        WatchHaptics.tap()
        timer?.invalidate()
        model.restTimer.skip()
        model.finishRest()
    }

    private func publishWidgetState() {
        let state = CadenceWatchWidgetState(
            workoutTitle: model.session?.title ?? "Workout",
            restEndsAt: model.restTimer.endsAt,
            restTotalSeconds: total,
            nextSet: nextSetText)
        guard state != lastWidgetState else { return }
        lastWidgetState = state
        CadenceWatchWidgetStore.save(state)
        reloadWidget()
    }

    private func reloadWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: "CadenceWatchSmartStackWidget")
    }

    private func format(_ seconds: Int) -> String {
        String(format: "%d:%02d", max(0, seconds) / 60, max(0, seconds) % 60)
    }
}
