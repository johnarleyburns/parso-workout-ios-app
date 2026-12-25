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
    @FocusState private var crownFocused: Bool
    @State private var activeSheet: ActiveSheet?
    @State private var showingPartners = false
    /// The weight and reps row as drawn; the partner button copies it.
    @State private var fieldsHeight = CGFloat(WatchSetEntryPresentation.metricFieldMinHeight)
    @State private var isLogging = false
    @State private var notSaved: WatchSetNotSavedDraft?
    @State private var submissionGate = SetSubmissionGate()
    @State private var directEntry: WatchSetDirectEntry?

    enum ActiveSheet: String, Identifiable {
        case effort, options, setType, info
        var id: String { rawValue }
    }

    init(model: WatchStrengthFlowModel) { self.bindableModel = model }

    private var increment: WeightIncrement { WeightIncrement(unit: model.unit) }

    var body: some View {
        if let notSaved {
            WatchSetNotSavedView(draft: notSaved, isRetrying: isLogging, onRetry: log,
                                 onBack: { self.notSaved = nil })
        } else if showingPartners {
            WatchPartnersView(model: model) { showingPartners = false }
        } else if let card = model.setCardState {
            page(card)
            .watchScreenTitle(verbatim: card.exerciseName.localizedExerciseName, showsBack: false)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            // The Crown target sits behind the page. A focusable page took the
            // first tap for itself, so buttons on it needed a second one.
            .background {
                Color.clear
                    .focusable()
                    .focused($crownFocused)
                    .digitalCrownRotation(crownBinding, from: crownRange.lowerBound, through: crownRange.upperBound,
                                          by: WatchSetCardMetricLayout.crownStep(weightFocused: focus == .weight,
                                                                               nonWeighted: card.isNonWeighted),
                                          sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
                    .accessibilityHidden(true)
            }
            .defaultFocus($crownFocused, true)
            .onAppear {
                focus = WatchSetEntryPolicy.initialFocus(isLoadAvailable: !isCurrentExerciseNonWeighted)
                crownFocused = true
            }
            .onChange(of: focus) { _, _ in
                crownFocused = true
            }
            .onChange(of: activeSheet) { _, sheet in
                if sheet == nil { crownFocused = true }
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
                case .options:
                    NavigationStack {
                        WatchSetOptionsView(
                            effortText: card.effortText,
                            setTypeTitle: setTypeTitle(card),
                            showsEffort: model.showsEffort,
                            onEffort: { activeSheet = .effort },
                            nextLifter: model.nextLifterName,
                            onNextLifter: {
                                activeSheet = nil
                                model.selectNextPerformer()
                            },
                            onSetType: { activeSheet = .setType })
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
            .accessibilityAction(named: Text("RPE")) {
                if model.showsEffort { activeSheet = .effort }
            }
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    toolbarActions(card)
                }
            }
        }
    }

    /// The set card scrolls vertically as a face while the minus / log / plus
    /// actions stay pinned in the bottom toolbar.
    private func page(_ card: WatchSetCardState) -> some View {
        ScrollView {
            bodyContent(card)
                .padding(.bottom, 8)
        }
    }

    private func header(_ card: WatchSetCardState) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            titleRow(card)
            if let last = WatchSetHeaderFormat.shortLastTime(card) {
                Text(last)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("watchSet.lastTime")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
    }

    /// The exercise name is the screen title; this line says which set it is.
    private func titleRow(_ card: WatchSetCardState) -> some View {
        Text(verbatim: WatchSetHeaderFormat.progressText(card))
            .watchBodyBold()
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityLabel(card.exerciseProgress.accessibilityLabel)
            .accessibilityIdentifier("watchSet.progress")
    }

    private var currentSetType: WatchSetTypeChoice {
        if model.isWarmupSet { return .warmup }
        if model.isDropSet { return .drop }
        return .working
    }

    private func setTypeTitle(_ card: WatchSetCardState) -> String {
        currentSetType.title
    }

    /// Who is lifting, as its own full-width row; opens the partner list. The
    /// same height as the weight and reps fields.
    private func lifterRow(_ lifter: String) -> some View {
        let isOwner = model.currentPerformerIsOwner
        return Button {
            WatchHaptics.tap()
            showingPartners = true
        } label: {
            HStack(spacing: 6) {
                Text(lifter)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .watchCaptionSemibold()
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(WatchMenuCardButtonStyle(
            fill: isOwner ? WatchTone.accentSoft : WatchTone.cardioDeep,
            foreground: isOwner ? WatchTone.accent : WatchTone.cardio,
            height: fieldsHeight))
        .accessibilityLabel(Text("\(lifter), current lifter"))
        .accessibilityIdentifier("watchStrength.lifterChip")
        .accessibilityHint(Text("Opens Partners"))
    }

    private func bodyContent(_ card: WatchSetCardState) -> some View {
        VStack(alignment: .leading, spacing: CGFloat(WatchSetEntryPresentation.headerSpacing)) {
            header(card)
            fields(card)
            if let lifter = card.lifterText {
                lifterRow(lifter)
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
            }
            if model.showsEffort {
                WatchSetEffortModeRow(selectedMode: model.effortMode,
                                      effortText: card.effortText) { mode in
                    var nextMode = bindableModel.effortMode
                    var nextValue = bindableModel.effortValue
                    WatchRPESelection.switchMode(mode, mode: &nextMode, value: &nextValue)
                    bindableModel.effortMode = nextMode
                    bindableModel.effortValue = nextValue
                    activeSheet = .effort
                }
                .padding(.horizontal, 8)
                .padding(.top, 4)
            }
            WatchSetFullWidthRowButton(title: "Details",
                                       systemImage: nil,
                                       identifier: "watchSet.details") {
                WatchHaptics.tap()
                activeSheet = .info
            }
            .padding(.horizontal, 8)
            WatchSetFullWidthRowButton(title: "More",
                                       systemImage: nil,
                                       identifier: "watchSet.more") {
                WatchHaptics.tap()
                activeSheet = .options
            }
            .padding(.horizontal, 8)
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
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                // Stacked at the largest text sizes, where one row is half of it.
                fieldsHeight = dynamicTypeSize >= .accessibility1 ? height / 2 : height
            }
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
        .disabled(isLogging)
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

    var currentExercise: Exercise? {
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
                    loadText: current.isNonWeighted ? String(localized: "BW") : "\(current.weightText) \(current.unitText)",
                    reps: current.reps)
                WatchHaptics.failure()
            }
            isLogging = false
            submissionGate.finish()
        }
    }
}
