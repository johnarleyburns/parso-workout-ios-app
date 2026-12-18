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
    @State private var notSaved: WatchSetNotSavedDraft?
    @State private var submissionGate = SetSubmissionGate()
    @State private var directEntry: WatchSetDirectEntry?

    enum ActiveSheet: String, Identifiable {
        case effort, lifters, options, setType, info
        var id: String { rawValue }
    }

    init(model: WatchStrengthFlowModel) { self.bindableModel = model }

    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }

    var body: some View {
        if let notSaved {
            WatchSetNotSavedView(draft: notSaved, isRetrying: isLogging, onRetry: log,
                                 onBack: { self.notSaved = nil })
        } else if let card = model.setCardState {
            page(card)
            .watchScreenTitle(WatchSetHeaderFormat.progressTitle(card), showsBack: false)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .focusable()
            .digitalCrownRotation(crownBinding, from: crownRange.lowerBound, through: crownRange.upperBound,
                                  by: WatchSetCardMetricLayout.crownStep(weightFocused: focus == .weight,
                                                                       nonWeighted: card.isNonWeighted),
                                  sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
            .onAppear {
                focus = WatchSetEntryPolicy.initialFocus(isLoadAvailable: !isCurrentExerciseNonWeighted)
            }
            .sheet(item: $directEntry) { target in
                NavigationStack {
                    WatchSetNumericEntrySheet(
                        target: target,
                        initialText: target == .weight ? card.weightText : "\(card.reps)",
                        unitText: target == .weight ? card.unitText : String(localized: "reps"),
                        onCommit: { applyDirectEntry($0, target: target) })
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .effort:
                    WatchRPEPickerSheet(mode: $bindableModel.effortMode,
                                        value: $bindableModel.effortValue)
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

    /// The whole set card fits inside the watch face without scrolling. The
    /// minus / log / plus actions stay pinned in the bottom toolbar.
    private func page(_ card: WatchSetCardState) -> some View {
        bodyContent(card)
    }

    private func header(_ card: WatchSetCardState) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            titleRow(card)
                .frame(maxWidth: .infinity)
            HStack(alignment: .center, spacing: 4) {
                if let last = WatchSetHeaderFormat.shortLastTime(card) {
                    Text(last)
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .lineLimit(1)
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
                            .watchCaptionSemibold()
                    }
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.accent)
                    .fixedSize(horizontal: true, vertical: false)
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

    private func titleRow(_ card: WatchSetCardState) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .center, spacing: 4) {
                Text(card.exerciseName.localizedExerciseName)
                    .watchBodyBold()
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(card.exerciseProgress.accessibilityLabel)
                    .accessibilityAddTraits(.isHeader)
                if let lifter = card.lifterText, lifter.count <= 10 {
                    lifterChip(lifter)
                }
                moreButton
            }
            if let lifter = card.lifterText, lifter.count > 10 {
                lifterChip(lifter)
            }
        }
    }

    private var moreButton: some View {
        Button {
            WatchHaptics.tap()
            activeSheet = .options
        } label: {
            Image(systemName: "ellipsis")
                .watchBodyBold()
                .frame(minWidth: 32, minHeight: 32, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Set options"))
        .accessibilityIdentifier("watchSet.more")
    }

    private var currentSetType: WatchSetTypeChoice {
        if model.isWarmupSet { return .warmup }
        if model.isDropSet { return .drop }
        return .working
    }

    private func setTypeTitle(_ card: WatchSetCardState) -> String {
        currentSetType.title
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
                .watchCaption()
                .padding(.horizontal, 8)
            }
            .background(WatchTone.canvas.ignoresSafeArea())
            .watchScreenTitle(card.exerciseName.localizedExerciseName)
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
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right")
            }
            .watchCaptionSemibold()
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

    private func bodyContent(_ card: WatchSetCardState) -> some View {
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
            onFocusReps: { focus = .reps },
            onDoubleTapWeight: { directEntry = .weight },
            onDoubleTapReps: { directEntry = .reps })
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

    private func applyDirectEntry(_ raw: String, target: WatchSetDirectEntry) {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        guard let entered = Double(normalized) else { return }
        switch target {
        case .weight:
            bindableModel.currentWeightDisplay = WatchSetEntryPolicy.clampedWeight(
                entered, to: increment.range)
            focus = .weight
        case .reps:
            bindableModel.currentReps = Double(WatchSetEntryPolicy.clampedReps(Int(entered.rounded())))
            focus = .reps
        }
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
        WatchHaptics.tap()
        Task { @MainActor in
            await Task.yield()
            if model.logSet() != nil, let payload = model.lastSyncPayload {
                WatchSyncSender.send(payload)
                WatchHaptics.success()
                notSaved = nil
            } else if let current = model.setCardState {
                notSaved = WatchSetNotSavedDraft(
                    exerciseName: current.exerciseName,
                    loadText: current.isNonWeighted ? "BW" : "\(current.weightText) \(current.unitText)",
                    reps: current.reps)
                WatchHaptics.failure()
            }
            isLogging = false
            submissionGate.finish()
        }
    }
}
