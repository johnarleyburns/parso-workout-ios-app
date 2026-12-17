import SwiftUI
import WidgetKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 Rest (screens 019 / 020 / 030 / 131): saved result on the
/// left, ring countdown with pulse on the right, next-set fields underneath,
/// and +30s / Skip or Start set below.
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
    @State private var showingSets = false

    init(model: WatchStrengthFlowModel) { self.bindableModel = model }

    private var remaining: Int { model.restTimer.remaining }
    private var isOver: Bool { !model.restTimer.isRunning && remaining == 0 }
    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }
    private var restExercise: Exercise? { model.restExercise }
    private var isNonWeighted: Bool { restExercise.map(SessionViewModel.isNonWeighted) ?? false }
    private var nextExerciseTitle: String {
        restExercise?.name.localizedExerciseName ?? String(localized: "Workout")
    }
    private var ringFraction: Double {
        isOver ? 1 : Double(remaining) / Double(max(total, remaining, 1))
    }

    var body: some View {
        Group {
            ViewThatFits(in: .vertical) {
                restContent
                ScrollView { restContent.padding(.bottom, 6) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .focusable()
        .digitalCrownRotation(crownBinding, from: crownRange.lowerBound, through: crownRange.upperBound,
                              by: crownStep, sensitivity: .medium, isContinuous: false,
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
        .sheet(isPresented: $showingSets) {
            NavigationStack { WatchTodaySetsView(model: model) }
        }
    }

    private var restContent: some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                Text(nextExerciseTitle)
                    .font(WatchType.bodySemibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 6) {
                savedBlock
                Spacer(minLength: 4)
                restRing
            }
            .padding(.horizontal, 8)
            .accessibilityIdentifier("watchRest.currentLifter")
            nextSetFields
                .padding(.horizontal, 8)
            if model.plannedRestApplied && !isOver {
                Text("Planned rest")
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.accent)
                    .accessibilityIdentifier("watchRest.planned")
            }
            Spacer(minLength: 0)
            if !isLuminanceReduced { controls }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var savedBlock: some View {
        let context = model.lastLoggedSetContext
        let result = context.map {
            "\(Format.weightValue($0.weightKg, unit: model.unit, decimals: 1)) × \($0.reps)"
        } ?? "—"
        let hasPartners = model.performerOptions.count > 1
        return VStack(alignment: .leading, spacing: 1) {
            if hasPartners {
                Text("\(model.lastPerformedByName ?? String(localized: "Me")) \(result)")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("\(model.currentPerformerName) next")
                    .font(WatchType.bodyBold)
                    .foregroundStyle(model.currentPerformerIsOwner ? WatchTone.accent : WatchTone.cardio)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            } else {
                Text("Saved")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
                Text(result)
                    .font(WatchType.title)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Button("Edit set ›") {
                WatchHaptics.tap()
                showingSets = true
            }
            .font(WatchType.captionSemibold)
            .foregroundStyle(WatchTone.cardio)
            .buttonStyle(.plain)
            .accessibilityIdentifier("watchRest.editSet")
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
                        .font(WatchType.bodySemibold)
                        .foregroundStyle(WatchTone.accent)
                } else if let ends = model.restTimer.endsAt {
                    Text(timerInterval: Date()...max(Date(), ends), countsDown: true)
                        .font(WatchType.bodyBold)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Text(format(remaining))
                        .font(WatchType.bodyBold)
                        .monospacedDigit()
                }
                if !isLuminanceReduced {
                    HStack(spacing: 2) {
                        Image(systemName: "heart.fill")
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.heart)
                        Text(WorkoutLayoutPolicy.pulseText(watchManager.currentBPM))
                            .font(WatchType.captionSemibold.monospacedDigit())
                            .foregroundStyle(WatchTone.primary)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityLabel(Text("Heart rate \(WorkoutLayoutPolicy.pulseText(watchManager.currentBPM))"))
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(width: 78, height: 78)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("watchRest.progress")
    }

    private var ringColor: Color {
        if isOver { return WatchTone.accent }
        return remaining <= 10 ? WatchTone.attention : WatchTone.accent
    }

    @ViewBuilder
    private var nextSetFields: some View {
        if let exercise = restExercise {
            Group {
                if isNonWeighted {
                    if dynamicTypeSize >= .accessibility1 {
                        VStack(spacing: 4) { nonWeightedLabel; repsField }
                    } else {
                        HStack(spacing: 4) { nonWeightedLabel; repsField }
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
                .padding(.horizontal, 10)
                .padding(.bottom, 6)
        } else {
            HStack(spacing: 4) {
                Button("+30s") {
                    WatchHaptics.tap()
                    model.addRestTime(30)
                    total += 30
                    publishWidgetState()
                    reloadWidget()
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .accessibilityLabel(Text("Add 30 seconds"))
                Button("Skip") { startNext() }
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityLabel(Text("Next set"))
                    .accessibilityIdentifier("watchRest.nextSet")
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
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
