import SwiftUI
import WidgetKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 R1–R2, A1 — rest you can read from the bench: a draining ring, the time,
/// heart rate, and the next set so the bar can be loaded. Double Tap starts the next set (today's
/// behaviour, kept); rest never auto-advances. Wrist down, the ring and time stay; HR hides.
struct WatchRestView: View {
    @Bindable var bindableModel: WatchStrengthFlowModel
    var model: WatchStrengthFlowModel { bindableModel }

    @Environment(AppSettings.self) private var watchSettings
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var timer: Timer?
    @State private var cues = WatchIntervalCuePlayer()
    @State private var total: Int = 1
    @State private var focus: WatchSetCardField = .weight
    /// Widget state is unchanged for the whole countdown; write it only when a
    /// real field changes, not on every one-second tick.
    @State private var lastWidgetState: CadenceWatchWidgetState?

    init(model: WatchStrengthFlowModel) {
        self.bindableModel = model
    }

    private var remaining: Int { model.restTimer.remaining }
    private var isOver: Bool { !model.restTimer.isRunning && remaining == 0 }
    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }
    private var restExercise: Exercise? { model.restExercise }
    private var isNonWeighted: Bool {
        restExercise.map(SessionViewModel.isNonWeighted) ?? false
    }

    var body: some View {
        VStack(spacing: 2) {
            WatchPageHeader(title: "Workout") {
                if model.performerOptions.count > 1 {
                    Text("Next · \(model.currentPerformerName)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTone.accent)
                        .lineLimit(1)
                        .accessibilityIdentifier("watchRest.nextLifter")
                }
            }
            ring
            nextSetCard
            if model.plannedRestApplied && !isOver {
                Text("Planned rest").font(.caption2).foregroundStyle(WatchTone.accent)
                    .accessibilityIdentifier("watchRest.planned")
            }
            if !isLuminanceReduced { controls }
        }
        .padding(.horizontal, 4)
        .focusable()
        .digitalCrownRotation(crownBinding,
                              from: crownRange.lowerBound,
                              through: crownRange.upperBound,
                              by: crownStep,
                              sensitivity: .medium,
                              isContinuous: false,
                              isHapticFeedbackEnabled: true)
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
                        // Speech is the cue when enabled; never bells/taps
                        // underneath it.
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
    }

    @ViewBuilder
    private var nextSetCard: some View {
        if let exercise = restExercise {
            Group {
                if isNonWeighted {
                    HStack(spacing: 4) {
                        Text("BW")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                        repsField
                    }
                } else if WatchSetCardMetricLayout.fields(isAccessibilitySize: dynamicTypeSize >= .accessibility1) == .stacked {
                    VStack(spacing: 3) {
                        weightField(exercise)
                        repsField
                    }
                } else {
                    HStack(spacing: 4) {
                        weightField(exercise)
                        repsField
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("watchRest.nextSet")
        }
    }

    private func weightField(_ exercise: Exercise) -> some View {
        WatchMetricField(
            value: model.currentWeightText,
            unit: model.unit.abbreviation,
            isFocused: focus == .weight,
            accessibilityName: Text("Next weight, \(exercise.name.localizedExerciseName)"),
            hint: Text("Select weight, then use the Digital Crown"),
            onFocus: { focus = .weight })
            .accessibilityIdentifier("watchRest.nextWeight")
    }

    private var repsField: some View {
        WatchMetricField(
            value: "\(Int(model.currentReps))",
            unit: String(localized: "rps"),
            isFocused: focus == .reps || isNonWeighted,
            accessibilityName: Text("Next reps"),
            hint: Text("Select reps, then use the Digital Crown"),
            onFocus: { focus = .reps })
            .accessibilityIdentifier("watchRest.nextReps")
    }

    private var crownBinding: Binding<Double> {
        focus == .weight && !isNonWeighted
            ? $bindableModel.currentWeightDisplay
            : $bindableModel.currentReps
    }

    private var crownRange: ClosedRange<Double> {
        focus == .weight && !isNonWeighted ? increment.range : 1...100
    }

    private var crownStep: Double {
        WatchSetCardMetricLayout.crownStep(weightFocused: focus == .weight,
                                           nonWeighted: isNonWeighted)
    }

    private var ring: some View {
        let fraction = isOver ? 1 : Double(remaining) / Double(max(total, remaining, 1))
        return ZStack {
            Circle().stroke(ringColor.opacity(0.2), lineWidth: 6)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(isOver || remaining <= 10 ? AnyShapeStyle(ringColor) : AnyShapeStyle(WatchTone.ringGradient), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: remaining)
                .shadow(color: ringColor.opacity(0.5), radius: isLuminanceReduced ? 0 : 4)
            VStack(spacing: 2) {
                if isOver {
                    Text("Lift!")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .lineLimit(1)
                        .foregroundStyle(WatchTone.accent)
                } else if let ends = model.restTimer.endsAt {
                    Text(timerInterval: Date()...max(Date(), ends), countsDown: true)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                } else {
                    Text(format(remaining)).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                }
                if !isLuminanceReduced {
                    Label(watchManager.currentBPM.map { "\(Int($0))" } ?? "--", systemImage: "heart.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WatchTone.heart)
                        .accessibilityLabel(Text("Heart rate \(watchManager.currentBPM.map { "\(Int($0))" } ?? "unknown")"))
                }
            }
        }
        .frame(width: 72, height: 72)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isOver ? Text("Rest over") : Text("Rest, \(format(remaining)) left"))
    }

    /// Green while resting, orange for the last 10 s so the end of rest is felt before it is read.
    private var ringColor: Color {
        isOver ? WatchTone.accent : (remaining <= 10 ? WatchTone.attention : WatchTone.accent)
    }

    @ViewBuilder
    private var controls: some View {
        if isOver {
            Button("Start set") { startNext() }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .handGestureShortcut(.primaryAction)
                .accessibilityIdentifier("watchRest.nextSet")
        } else {
            HStack(spacing: 6) {
                Button("+30") {
                    WatchHaptics.tap()
                    model.addRestTime(30)
                    total += 30
                    publishWidgetState()
                    reloadWidget()
                }
                .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                .accessibilityLabel(Text("Add 30 seconds"))
                Button { startNext() } label: { Image(systemName: "forward.end.fill") }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityLabel(Text("Next set"))
                    .accessibilityIdentifier("watchRest.nextSet")
            }
        }
    }

    private var nextSetText: String? {
        guard let exercise = model.restExercise else { return nil }
        // R1: the numbers first, so the bar can be loaded even when a long name truncates.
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
