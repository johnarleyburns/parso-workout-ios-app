import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch concept Set Card: pre-filled weight/reps numbers, progress, RPE/info
/// access, and − / log / + action tiles. Crown adjusts the focused field and Double Tap logs.
struct WatchSetKeypadView: View {
    @Bindable var bindableModel: WatchStrengthFlowModel
    var model: WatchStrengthFlowModel { bindableModel }

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var focus: WatchSetCardField = .weight
    @State private var showingMore = false
    @State private var showingLifters = false
    @State private var isLogging = false
    @State private var submissionGate = SetSubmissionGate()
    @State private var showingExerciseInfo = false
    init(model: WatchStrengthFlowModel) { self.bindableModel = model }

    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }

    var body: some View {
        if let card = model.setCardState {
            GeometryReader { proxy in
                let innerWidth = max(0, proxy.size.width - 24)
                let row = WorkoutLayoutPolicy.actionRowLayout(innerWidth: Double(innerWidth))
                let actionHeight: CGFloat = row == .single ? 48 : 92
                let remainingBody = max(0, proxy.size.height - actionHeight - 6)
                let placement = WorkoutLayoutPolicy.actionPlacement(remainingBodyHeight: Double(remainingBody))
                page(card, placement: placement)
            }
        }
    }

    private func page(_ card: WatchSetCardState,
                      placement: WorkoutLayoutPolicy.ActionPlacement) -> some View {
        Group {
            if placement == .scroll {
                ScrollView {
                    VStack(spacing: 0) {
                        bodyContent(card, isCompact: true)
                        actions(card)
                    }
                }
            } else {
                // Height algorithm §2: full content, then compact content,
                // then vertical scroll. Trying compact before scrolling keeps
                // the default entry visible on shorter watches while still
                // moving last-time copy to the info sheet.
                ViewThatFits(in: .vertical) {
                    pinnedColumn(card, compact: false)
                    pinnedColumn(card, compact: true)
                    ScrollView {
                        VStack(spacing: 0) {
                            bodyContent(card, isCompact: true)
                            actions(card)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .focusable()
        .digitalCrownRotation(crownBinding, from: crownRange.lowerBound, through: crownRange.upperBound,
                              by: WatchSetCardMetricLayout.crownStep(weightFocused: focus == .weight,
                                                                   nonWeighted: card.isNonWeighted),
                              sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
        .onAppear {
            focus = WatchSetEntryPolicy.initialFocus(isLoadAvailable: !isCurrentExerciseNonWeighted)
        }
        .sheet(isPresented: $showingMore) {
            NavigationStack {
                WatchRPEPickerSheet(
                    onSelect: selectRPE,
                    selected: model.effortMode.rpeValue(from: model.effortValue).map { Int($0) })
            }
        }
        .sheet(isPresented: $showingLifters) {
            NavigationStack { WatchPartnersView(model: model) }
        }
        .sheet(isPresented: $showingExerciseInfo) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        if let last = card.lastTimeText {
                            Text(last)
                                .foregroundStyle(WatchTone.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("watchSet.info.lastTime")
                        }
                        if let exercise = currentExercise {
                            WatchExerciseDetailContent(exercise: exercise)
                        } else {
                            Text("No exercise details available")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(WatchType.caption)
                    .padding(.horizontal, 8)
                }
                .navigationTitle(card.exerciseName.localizedExerciseName)
                .navigationBarTitleDisplayMode(.inline)
            }
        }
        .accessibilityAction(named: Text("Log set")) { log() }
        .accessibilityAction(named: Text("RPE")) { showingMore = true }
    }

    private func pinnedColumn(_ card: WatchSetCardState, compact: Bool) -> some View {
        VStack(spacing: 0) {
            bodyContent(card, isCompact: compact)
            Spacer(minLength: 0)
            actions(card)
        }
    }

    private func header(_ card: WatchSetCardState) -> some View {
        VStack(spacing: 1) {
            progressLabel(card)
                .font(WatchType.captionSemibold)
                .foregroundStyle(WatchTone.secondary)
                .frame(maxWidth: .infinity)
            if card.lifterText != nil {
                nameRow(card)
            }
            ZStack {
                HStack(spacing: 0) {
                    Button {
                        showingMore = true
                    } label: {
                        Group {
                            if let effort = card.effortText {
                                Text(effort)
                            } else {
                                Text("RPE")
                            }
                        }
                        .foregroundStyle(WatchTone.accent)
                        .frame(minWidth: 44, minHeight: 28, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("RPE"))
                    .accessibilityIdentifier("watchSet.more")
                    Spacer(minLength: 0)
                    Button {
                        showingExerciseInfo = true
                    } label: {
                        Image(systemName: "info.circle")
                            .frame(minWidth: 44, minHeight: 28, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Exercise info"))
                    .accessibilityIdentifier("watchSet.exerciseInfo")
                }
            }
            if card.lifterText == nil {
                Text(card.exerciseName.localizedExerciseName)
                    .font(WatchType.title)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(card.exerciseProgress.accessibilityLabel)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .font(WatchType.captionSemibold)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }

    @ViewBuilder
    private func progressLabel(_ card: WatchSetCardState) -> some View {
        if let ordinal = WatchSetEntryPolicy.ordinal(
            completedWorkingSets: card.exerciseProgress.completedSetCount,
            plannedWorkingSets: card.exerciseProgress.plannedSetCount,
            hasKnownTarget: card.exerciseProgress.plannedSetCount > 0) {
            switch ordinal {
            case .planned(let current, let total):
                Text(verbatim: "\(current)/\(total)")
                    .monospacedDigit()
                    .accessibilityLabel(Text("Set \(current) of \(total)"))
            case .completed(let completed):
                Text("\(completed) sets")
                    .monospacedDigit()
            }
        } else {
            Text("\(0) sets")
                .monospacedDigit()
        }
    }

    private func nameRow(_ card: WatchSetCardState) -> some View {
        let name = Text(card.exerciseName.localizedExerciseName)
            .font(WatchType.bodyBold)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(card.exerciseProgress.accessibilityLabel)
            .accessibilityAddTraits(.isHeader)
        return Group {
            if let lifter = card.lifterText,
               WatchSetEntryPolicy.lifterChipBesideName(performerCount: model.performerOptions.count,
                                                        fits: true) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 6) {
                        name
                        lifterChip(lifter)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        name
                        lifterChip(lifter)
                    }
                }
            } else if let lifter = card.lifterText {
                VStack(alignment: .leading, spacing: 2) {
                    name
                    lifterChip(lifter)
                }
            } else {
                name
            }
        }
    }

    private func lifterChip(_ lifter: String) -> some View {
        let isOwner = model.currentPerformerIsOwner
        return Button {
            showingLifters = true
        } label: {
            HStack(spacing: 2) {
                Text(lifter)
                Image(systemName: "chevron.right")
            }
            .font(WatchType.captionSemibold)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .frame(minHeight: CGFloat(WatchSetEntryPresentation.lifterChipMinHeight))
            .background(Capsule().fill(isOwner ? WatchTone.accentSoft : WatchTone.cardioDeep))
            .foregroundStyle(isOwner ? WatchTone.accent : WatchTone.cardio)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(lifter), current lifter"))
        .accessibilityIdentifier("watchStrength.lifterChip")
        .accessibilityHint(Text("Choose who lifts next"))
    }

    private func bodyContent(_ card: WatchSetCardState, isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: CGFloat(WatchSetEntryPresentation.headerSpacing)) {
            header(card)
            if !isCompact, let last = card.lastTimeText {
                Text(last)
                    .font(WatchType.caption)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchSet.lastTimeToast")
            }
            fields(card)
        }
        .padding(.top, 2)
    }

    private func fields(_ card: WatchSetCardState) -> some View {
        WatchSetMetricFields(
            weightText: card.weightText,
            unitText: card.unitText,
            reps: card.reps,
            focus: focus,
            isNonWeighted: card.isNonWeighted,
            isAccessibilitySize: dynamicTypeSize >= .accessibility1,
            weightAccessibilityName: Text("Weight"),
            repsAccessibilityName: Text("Reps"),
            weightHint: Text("Select weight, then use the plus and minus buttons or turn the Digital Crown"),
            repsHint: Text("Select reps, then use the plus and minus buttons or turn the Digital Crown"),
            weightID: "watchWeight.current",
            repsID: "watchReps.current",
            nonWeightedID: "watchSet.nonWeighted",
            onFocusWeight: { focus = .weight },
            onFocusReps: { focus = .reps })
            .padding(.horizontal, 8)
            .padding(.top, CGFloat(WatchSetEntryPresentation.fieldTopSpacing))
    }

    private func actions(_ card: WatchSetCardState) -> some View {
        let isWeight = focus == .weight && !card.isNonWeighted
        let amount = isWeight ? WatchSetCardMetricLayout.buttonWeightStep(unit: model.unit) : 1
        let unitLabel = isWeight ? card.unitText : String(localized: "reps")
        return WatchTripleActionLayout(gap: 6) {
            Button {
                adjustFocusedValue(by: -amount)
            } label: {
                Image(systemName: "minus")
            }
            .buttonStyle(WatchSetActionButtonStyle())
            .disabled(isLogging)
            .accessibilityLabel(Text("Subtract \(stepText(amount)) \(unitLabel)"))
            .accessibilityIdentifier(isWeight ? "watchWeight.minus" : "watchReps.minus")

            logButton(card)

            Button {
                adjustFocusedValue(by: amount)
            } label: {
                Image(systemName: "plus")
            }
            .buttonStyle(WatchSetActionButtonStyle())
            .disabled(isLogging)
            .accessibilityLabel(Text("Add \(stepText(amount)) \(unitLabel)"))
            .accessibilityIdentifier(isWeight ? "watchWeight.plus" : "watchReps.plus")
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private func logButton(_ card: WatchSetCardState) -> some View {
        Button {
            log()
        } label: {
            if isLogging {
                ProgressView()
            } else {
                Image(systemName: WatchSetEntryPresentation.logButtonSystemImage)
            }
        }
        .buttonStyle(WatchSetActionButtonStyle(fill: WatchTone.confirmation, foreground: .black))
        .disabled(isLogging || isLuminanceReduced)
        .opacity(isLuminanceReduced ? 0 : 1)
        .handGestureShortcut(.primaryAction)
        .accessibilityLabel(Text(card.logTitle))
        .accessibilityIdentifier("logSetButton")
    }

    private func adjustFocusedValue(by amount: Double) {
        if focus == .weight && !isCurrentExerciseNonWeighted {
            let next = WatchSetEntryPolicy.clampedWeight(model.currentWeightDisplay + amount,
                                                         to: increment.range)
            bindableModel.currentWeightDisplay = next
        } else {
            bindableModel.currentReps = Double(WatchSetEntryPolicy.clampedReps(Int(model.currentReps) + Int(amount)))
        }
        WatchHaptics.tap()
    }

    private func stepText(_ value: Double) -> String {
        value == value.rounded() ? String(format: "%.0f", value) : String(format: "%.1f", value)
    }

    private func selectRPE(_ choice: Int?) {
        WatchHaptics.tap()
        var mode = model.effortMode
        var value = model.effortValue
        WatchRPESelection.apply(choice, mode: &mode, value: &value)
        model.effortMode = mode
        model.effortValue = value
        showingMore = false
    }

    private var crownBinding: Binding<Double> {
        focus == .weight && !isCurrentExerciseNonWeighted
            ? $bindableModel.currentWeightDisplay
            : $bindableModel.currentReps
    }

    private var crownRange: ClosedRange<Double> {
        focus == .weight && !isCurrentExerciseNonWeighted ? increment.range : 1...100
    }

    private var isCurrentExerciseNonWeighted: Bool {
        guard case .keypad(let exercise) = model.stage else { return false }
        return SessionViewModel.isNonWeighted(exercise)
    }

    private var currentExercise: Exercise? {
        guard case .keypad(let exercise) = model.stage else { return nil }
        return exercise
    }

    @MainActor
    private func log() {
        guard !isLogging else { return }
        guard submissionGate.begin() else { return }
        isLogging = true
        WatchHaptics.success()
        Task { @MainActor in
            await Task.yield()
            if model.logSet() != nil, let payload = model.lastSyncPayload {
                WatchSyncSender.send(payload)
            }
            isLogging = false
            submissionGate.finish()
        }
    }
}
