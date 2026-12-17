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
    @State private var activeSheet: ActiveSheet?
    @State private var isLogging = false
    @State private var submissionGate = SetSubmissionGate()

    enum ActiveSheet: String, Identifiable {
        case effort, lifters, options, setType, info
        var id: String { rawValue }
    }

    init(model: WatchStrengthFlowModel) { self.bindableModel = model }

    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }

    var body: some View {
        if let card = model.setCardState {
            page(card)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .focusable()
            .digitalCrownRotation(crownBinding, from: crownRange.lowerBound, through: crownRange.upperBound,
                                  by: WatchSetCardMetricLayout.crownStep(weightFocused: focus == .weight,
                                                                       nonWeighted: card.isNonWeighted),
                                  sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
            .onAppear {
                focus = WatchSetEntryPolicy.initialFocus(isLoadAvailable: !isCurrentExerciseNonWeighted)
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .effort:
                    NavigationStack {
                        WatchRPEPickerSheet(
                            onSelect: selectRPE,
                            selected: model.effortMode.rpeValue(from: model.effortValue).map { Int($0) })
                    }
                case .lifters:
                    NavigationStack { WatchPartnersView(model: model) }
                case .options:
                    NavigationStack {
                        WatchSetOptionsView(
                            effortText: card.effortText,
                            setTypeTitle: setTypeTitle(card),
                            onEffort: { activeSheet = .effort },
                            onSetType: { activeSheet = .setType },
                            onExerciseInfo: { activeSheet = .info })
                    }
                case .setType:
                    NavigationStack {
                        WatchSetTypeView(selected: currentSetType) { choice in
                            switch choice {
                            case .warmup:
                                if !model.isWarmupSet { model.toggleWarmup() }
                            case .working:
                                model.isWarmupSet = false
                                model.isDropSet = false
                            case .drop:
                                if !model.isDropSet { model.toggleDropSet() }
                            }
                        }
                    }
                case .info:
                    exerciseInfoSheet(card)
                }
            }
            .accessibilityAction(named: Text("Log set")) { log() }
            .accessibilityAction(named: Text("RPE")) { activeSheet = .effort }
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    toolbarActions(card)
                }
            }
        }
    }

    /// Body content scrolls if needed. The minus / log / plus actions live in
    /// the bottom toolbar so they never scroll away with the set fields.
    @ViewBuilder
    private func page(_ card: WatchSetCardState) -> some View {
        ViewThatFits(in: .vertical) {
            bodyContent(card, isCompact: false)
            bodyContent(card, isCompact: true)
            ScrollView {
                bodyContent(card, isCompact: true)
            }
        }
    }

    private func header(_ card: WatchSetCardState) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            progressLabel(card)
                .font(WatchType.bodyBold)
                .foregroundStyle(WatchTone.primary)
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .center, spacing: 6) {
                Button {
                    WatchHaptics.tap()
                    activeSheet = .options
                } label: {
                    Text(card.exerciseName.localizedExerciseName)
                        .font(WatchType.title)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel(card.exerciseProgress.accessibilityLabel)
                        .accessibilityAddTraits(.isHeader)
                }
                .buttonStyle(.plain)
                if let lifter = card.lifterText {
                    lifterChip(lifter)
                } else {
                    Button {
                        WatchHaptics.tap()
                        activeSheet = .options
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(WatchType.bodyBold)
                            .frame(minWidth: 44, minHeight: 32, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Set options"))
                    .accessibilityIdentifier("watchSet.more")
                }
            }
            .frame(maxWidth: .infinity)
            HStack(alignment: .center, spacing: 4) {
                if let last = shortLastTime(card) {
                    Text(last)
                        .font(WatchType.captionSemibold)
                        .foregroundStyle(WatchTone.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchSet.lastTime")
                }
                Spacer(minLength: 2)
                Button {
                    WatchHaptics.tap()
                    activeSheet = .effort
                } label: {
                    HStack(spacing: 2) {
                        Text(card.effortText ?? String(localized: "RPE"))
                        Image(systemName: "chevron.right")
                            .font(WatchType.captionSemibold)
                    }
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.accent)
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(card.effortText ?? String(localized: "RPE")))
                .accessibilityIdentifier("watchSet.rpe")
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 8)
    }

    private var currentSetType: WatchSetTypeChoice {
        if model.isWarmupSet { return .warmup }
        if model.isDropSet { return .drop }
        return .working
    }

    private func setTypeTitle(_ card: WatchSetCardState) -> String {
        currentSetType.title
    }

    private func shortLastTime(_ card: WatchSetCardState) -> String? {
        guard let raw = card.lastTimeText else { return nil }
        var value = raw.replacingOccurrences(of: "Last time ", with: "Last ")
        if let range = value.range(of: " · ") { value = String(value[..<range.lowerBound]) }
        if !card.unitText.isEmpty {
            value = value.replacingOccurrences(of: " \(card.unitText)", with: "")
        }
        return value
    }

    @ViewBuilder
    private func progressLabel(_ card: WatchSetCardState) -> some View {
        if let ordinal = WatchSetEntryPolicy.ordinal(
            completedWorkingSets: card.exerciseProgress.completedSetCount,
            plannedWorkingSets: card.exerciseProgress.plannedSetCount,
            hasKnownTarget: card.exerciseProgress.plannedSetCount > 0) {
            switch ordinal {
            case .planned(let current, let total):
                Text(verbatim: "Set \(current)/\(total) ›")
                    .accessibilityLabel(Text("Set \(current) of \(total)"))
            case .completed(let completed):
                Text("\(completed) sets")
            }
        } else {
            Text("0 sets")
        }
    }

    @ViewBuilder
    private func exerciseInfoSheet(_ card: WatchSetCardState) -> some View {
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
            .background(WatchTone.canvas.ignoresSafeArea())
            .navigationTitle(card.exerciseName.localizedExerciseName)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func lifterChip(_ lifter: String) -> some View {
        let isOwner = model.currentPerformerIsOwner
        return Button {
            activeSheet = .lifters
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
            header(card); fields(card)
        }.padding(.top, 2)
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

    private func toolbarActions(_ card: WatchSetCardState) -> some View {
        let isWeight = focus == .weight && !card.isNonWeighted
        let amount = isWeight ? WatchSetCardMetricLayout.buttonWeightStep(unit: model.unit) : 1
        let unitLabel = isWeight ? card.unitText : String(localized: "reps")
        return HStack(spacing: 6) {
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
        .frame(maxWidth: .infinity)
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
        activeSheet = nil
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
