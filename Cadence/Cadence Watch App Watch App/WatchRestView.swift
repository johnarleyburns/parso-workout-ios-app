import SwiftUI
import WidgetKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Rest you can read from the bench: the next exercise/lifter, a linear
/// countdown with heart rate, the next set so the bar can be loaded, and
/// +30s / Skip. Double Tap starts the next set; rest never auto-advances.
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
    private var nextExerciseTitle: String {
        restExercise?.name.localizedExerciseName ?? String(localized: "Workout")
    }
    private var ringFraction: Double {
        isOver ? 1 : Double(remaining) / Double(max(total, remaining, 1))
    }

    var body: some View {
        GeometryReader { proxy in
            let placement = WorkoutLayoutPolicy.actionPlacement(
                remainingBodyHeight: Double(max(0, proxy.size.height - 44 - 6)))
            restPage(placement: placement)
        }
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
            focus = WatchSetEntryPolicy.initialFocus(isLoadAvailable: !isNonWeighted)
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
    }

    private func restPage(placement: WorkoutLayoutPolicy.ActionPlacement) -> some View {
        Group {
            if placement == .scroll {
                ScrollView {
                    VStack(spacing: 4) {
                        restBody
                        if !isLuminanceReduced { controls }
                    }
                    .padding(.bottom, 6)
                }
            } else {
                ViewThatFits(in: .vertical) {
                    VStack(spacing: 4) {
                        restBody
                        Spacer(minLength: 0)
                        if !isLuminanceReduced { controls }
                    }
                    ScrollView {
                        VStack(spacing: 4) {
                            restBody
                            if !isLuminanceReduced { controls }
                        }
                        .padding(.bottom, 6)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var restBody: some View {
        VStack(spacing: 4) {
            if model.performerOptions.count > 1 {
                WatchPageHeader(title: "Rest")
                HStack(alignment: .center, spacing: 6) {
                    WatchConceptBodyBoldText(text: nextExerciseTitle)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    lifterPill
                }
                .padding(.horizontal, 8)
                .accessibilityIdentifier("watchRest.currentLifter")
            } else {
                WatchPageHeader(title: LocalizedStringKey(nextExerciseTitle))
            }
            HStack(alignment: .center, spacing: 4) {
                timeLabel
                Spacer(minLength: 4)
                if !isLuminanceReduced { pulseLabel }
            }
            .padding(.horizontal, 8)
            if model.performerOptions.count <= 1 {
                WatchLinearProgressBar(progress: ringFraction, tint: ringColor)
                    .padding(.horizontal, 8)
                    .accessibilityIdentifier("watchRest.progress")
            }
            nextSetCard
            if model.plannedRestApplied && !isOver {
                Text("Planned rest")
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.accent)
                    .accessibilityIdentifier("watchRest.planned")
            }
        }
    }

    private var lifterPill: some View {
        Text(model.currentPerformerName)
            .font(WatchType.captionSemibold)
            .foregroundStyle(WatchTone.accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(WatchTone.accentSoft))
            .accessibilityLabel(Text("Lifter \(model.currentPerformerName)"))
    }

    @ViewBuilder
    private var timeLabel: some View {
        if isOver {
            Text("Lift!")
                .font(WatchType.bodyBold)
                .lineLimit(1)
                .foregroundStyle(WatchTone.accent)
        } else if let ends = model.restTimer.endsAt {
            Text(timerInterval: Date()...max(Date(), ends), countsDown: true)
                .font(WatchType.title)
                .monospacedDigit()
        } else {
            Text(format(remaining))
                .font(WatchType.title)
                .monospacedDigit()
        }
    }

    private var pulseLabel: some View {
        Label(WorkoutLayoutPolicy.pulseText(watchManager.currentBPM), systemImage: "heart.fill")
            .font(WatchType.bodySemibold)
            .foregroundStyle(WatchTone.heart)
            .accessibilityLabel(Text("Heart rate \(watchManager.currentBPM.map { "\(Int($0))" } ?? "unknown")"))
    }

    private var ringColor: Color {
        isOver ? WatchTone.accent : (remaining <= 10 ? WatchTone.attention : WatchTone.accent)
    }

    @ViewBuilder
    private var nextSetCard: some View {
        if let exercise = restExercise {
            Group {
                if isNonWeighted {
                    Group {
                        if dynamicTypeSize >= .accessibility1 {
                            VStack(spacing: 4) {
                                nonWeightedLabel
                                repsField
                            }
                        } else {
                            HStack(spacing: 4) {
                                nonWeightedLabel
                                repsField
                            }
                        }
                    }
                } else {
                    WatchSetFieldsLayout(
                        spacing: 4,
                        stacked: WatchSetCardMetricLayout.fields(
                            isAccessibilitySize: dynamicTypeSize >= .accessibility1) == .stacked) {
                        weightField(exercise)
                        repsField
                    }
                }
            }
            .padding(.horizontal, 8)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("watchRest.nextSet")
        }
    }

    private var nonWeightedLabel: some View {
        Text("BW")
            .font(WatchType.captionBold)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityLabel(Text("Bodyweight, no external load"))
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
            unit: String(localized: "reps"),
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

    @ViewBuilder
    private var controls: some View {
        if isOver {
            Button("Start set") { startNext() }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .handGestureShortcut(.primaryAction)
                .accessibilityIdentifier("watchRest.nextSet")
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    addThirtyButton
                    skipButton
                }
                VStack(spacing: 4) {
                    addThirtyButton
                    skipButton
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
    }

    private var addThirtyButton: some View {
        Button("+30s") {
            WatchHaptics.tap()
            model.addRestTime(30)
            total += 30
            publishWidgetState()
            reloadWidget()
        }
        .buttonStyle(WatchPillStyle(kind: .secondary))
        .accessibilityLabel(Text("Add 30 seconds"))
    }

    private var skipButton: some View {
        Button("Skip") { startNext() }
            .buttonStyle(WatchPillStyle(kind: .secondary))
            .handGestureShortcut(.primaryAction)
            .accessibilityLabel(Text("Next set"))
            .accessibilityIdentifier("watchRest.nextSet")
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
