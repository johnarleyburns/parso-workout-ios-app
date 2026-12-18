import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Full-screen add/edit set entry. The filename is retained to avoid changing
/// the Xcode project graph; the old inline implementation is no longer used.
struct InlineSetEditorView: View {
    @Environment(AppSettings.self) private var settings
    let config: InlineEditorConfig
    let wouldBePR: ((Double, Int) -> Bool)?
    let onSave: (SetDraft) -> Void
    let onDelete: (() -> Void)?
    let onCancel: () -> Void
    let onActivity: () -> Void
    let onEffortMode: (WatchEffortMode) -> Void
    let onAddPartner: (() -> Void)?
    let initialDraft: ExpandedSetDraftModel

    @State var draft: ExpandedSetDraftModel
    @State private var increment: Double
    @State var typedWeight: String
    @State var typedReps: String
    @State var hasExplicitWeightEntry: Bool
    @State var keypadPresented = false
    @State var repsKeypadPresented = false
    @State var keypadError: String?
    @State private var deletePresented = false
    @State var performerID: UUID?
    @State var showHistory = false
    @State var historyPresented = false
    @State var partnersPresented = false
    @State var effortPresented = false
    @State private var discardPresented = false
    @State private var pageGutter: CGFloat = 16

    init(config: InlineEditorConfig, wouldBePR: ((Double, Int) -> Bool)?,
         onSave: @escaping (SetDraft) -> Void, onDelete: (() -> Void)?,
         onCancel: @escaping () -> Void, onActivity: @escaping () -> Void,
         onEffortMode: @escaping (WatchEffortMode) -> Void = { _ in },
         onAddPartner: (() -> Void)? = nil) {
        self.config = config; self.wouldBePR = wouldBePR; self.onSave = onSave
        self.onDelete = onDelete; self.onCancel = onCancel; self.onActivity = onActivity
        self.onEffortMode = onEffortMode
        self.onAddPartner = onAddPartner
        let value = Double(config.weight.replacingOccurrences(of: ",", with: ".")) ?? 0
        let initial = ExpandedSetDraftModel(weight: value, reps: config.reps,
                                            rpe: config.rpe.map(Double.init), unit: config.unit,
                                            effortMode: config.effortMode)
        self.initialDraft = initial
        _draft = State(initialValue: initial)
        _increment = State(initialValue: config.unit == .pounds ? 5 : 2.5)
        _typedWeight = State(initialValue: config.weight)
        _typedReps = State(initialValue: "\(config.reps)")
        _hasExplicitWeightEntry = State(initialValue: !config.weight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        _performerID = State(initialValue: config.performerID)
    }

    var weightText: String {
        ExpandedSetDraftModel.displayWeightText(draft.weight,
                                                hasExplicitEntry: hasExplicitWeightEntry,
                                                bodyweight: config.bodyweight)
    }
    var isPR: Bool { wouldBePR?(draft.canonicalWeightKg, draft.reps) ?? false }
    var effortValueText: String {
        draft.effort.map { "\(Int($0.rounded()))" } ?? "—"
    }
    var effortAccessibilityText: String {
        if let effort = draft.effort {
            return "\(draft.effortMode.displayName) \(Int(effort.rounded()))"
        }
        return String(localized: "No effort selected")
    }
    var hasUnsavedChanges: Bool {
        draft != initialDraft || performerID != config.performerID
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    if config.hasPartners {
                        performerTopSelector
                    }
                    headerContext
                    previousValuesSection
                    if config.nonWeighted {
                        Label("Non-weighted movement · no load entry", systemImage: "figure.strengthtraining.traditional")
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cadenceCard()
                    } else {
                        weightSection
                    }
                    repsSection
                    if config.effortMode == .rpe || config.effortMode == .rir { effortInlineSection }
                    if isPR {
                        Label("Would be a PR", systemImage: "trophy.fill")
                            .foregroundStyle(CadenceTheme.achievementText)
                            .cadenceFont(.bodySemibold)
                    }
                }
                .padding(.horizontal, pageGutter)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CGFloat(LayoutMetrics.setEditorFooterGap))
                .frame(maxWidth: DashboardLayoutPolicy.centeredMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { width in
                pageGutter = width >= 600 ? 24 : 16
            }
            .safeAreaInset(edge: .bottom) { footer }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(Text("\(config.exerciseName.localizedExerciseName) · \(config.setNumberText)"))
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(hasUnsavedChanges)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel",
                                             accessibilityIdentifier: "setEditor.cancel") {
                        if hasUnsavedChanges { discardPresented = true } else { onCancel() }
                    }
                }
                if onDelete != nil { ToolbarItem(placement: .topBarTrailing) { CadenceToolbarIconButton(systemImage: "trash", label: "Delete", tint: CadenceTheme.destructive, role: .destructive) { deletePresented = true }.accessibilityIdentifier("setEditor.delete") } }
            }
            .confirmationDialog("Discard changes?", isPresented: $discardPresented, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { onCancel() }
                Button("Keep editing", role: .cancel) { }
            }
            .alert("Delete \(config.exerciseName), \(config.setNumberText)?", isPresented: $deletePresented) {
                Button("Delete", role: .destructive) { Haptics.restComplete(); onDelete?() }
                Button("Cancel", role: .cancel) { }
            } message: { Text("This set will be removed from the workout.") }
            .sheet(isPresented: $historyPresented) {
                setEditorSheet(title: "History") { historySection }
            }
            .sheet(isPresented: $partnersPresented) {
                setEditorSheet(title: "Partner") { performerSection }
            }
            .sheet(isPresented: $effortPresented) {
                setEditorSheet(title: "Effort") { effortSection }
            }
            .sheet(isPresented: $keypadPresented) { keypad }
            .sheet(isPresented: $repsKeypadPresented) { repsKeypad }
        }
        // Leave the live workout header (elapsed / BPM / Work-Rest) visible
        // above the editor instead of covering it with a full-height sheet.
        // Partner sessions carry one extra selector row, so the detent grows
        // rather than letting Reps hide behind the Log footer.
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("setEditor.sheet")
        // Performer selection changes attribution/history only. The current
        // reps and load are the user's in-progress set, so switching the partner
        // at the end of entry must never overwrite work already typed.
    }

    private var headerContext: some View {
        VStack(spacing: 4) {
            HStack(alignment: .center, spacing: 8) {
                if config.setTotal > 0 {
                    setProgressRing
                    Text("\(config.setNumber)/\(config.setTotal)")
                        .cadenceFont(.bodySemibold)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("setEditor.setGauge")
                        .accessibilityLabel("Set \(config.setNumber) of \(config.setTotal)")
                }
                Text(config.exerciseName.localizedExerciseName)
                    .cadenceFont(.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("setEditor.exerciseName")
                Menu {
                    Button {
                        showHistory = true
                        historyPresented = true
                    } label: {
                        Label("History", systemImage: "clock.arrow.circlepath")
                    }
                    .accessibilityIdentifier("setEditor.menu.history")
                    Button { partnersPresented = true } label: {
                        Label("Partner", systemImage: "person.2")
                    }
                    .accessibilityIdentifier("setEditor.menu.partner")
                    Button { effortPresented = true } label: {
                        Label("Effort", systemImage: "flame")
                    }
                    .accessibilityIdentifier("setEditor.menu.effort")
                } label: {
                    Image(systemName: "ellipsis")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .frame(width: 44, height: 44)
                }
                .cadenceStableMenu()
                .accessibilityIdentifier("setEditor.menu")
                .accessibilityLabel("Set options")
            }
            if let context = config.recordedText {
                Text(context).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var weightSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(config.bodyweight ? "Added weight" : "Weight")
                    .cadenceFont(.bodySemibold)
                    .fixedSize()
                // Plate/increment chips wrap in source order instead of
                // clipping inside a horizontal scroller.
                CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
                    ForEach(ExpandedSetDraftModel.increments(for: config.unit), id: \.self) { value in
                        CadenceFilterPill(
                            title: incrementLabel(value),
                            isSelected: increment == value) {
                            increment = value
                        }
                        .accessibilityIdentifier("setEditor.weight.increment.\(displayID(value))")
                    }
                }
                .frame(minHeight: CGFloat(LayoutMetrics.chipMinHeight))
            }
            if config.bodyweight { Text("Bodyweight - added weight only").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    weightStepButton("−", label: "Decrease weight",
                                     identifier: "setEditor.weight.minus") {
                        hasExplicitWeightEntry = true
                        draft.adjustWeight(by: -increment)
                        Haptics.selection()
                    }
                    Button { typedWeight = weightText; keypadPresented = true } label: {
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            Text(weightText)
                                .scaledSystemFont(32, relativeTo: .title2, weight: .bold, design: .rounded)
                                .monospacedDigit()
                                .fixedSize(horizontal: false, vertical: true)
                            Text(config.unit.abbreviation).cadenceFont(.title)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("setEditor.weightValue")
                    .accessibilityValue("\(weightText) \(config.unit.abbreviation)")
                    weightStepButton("+", label: "Increase weight",
                                     identifier: "setEditor.weight.plus") {
                        hasExplicitWeightEntry = true
                        draft.adjustWeight(by: increment)
                        Haptics.selection()
                    }
                }
                VStack(spacing: 12) {
                    weightValueButton
                    HStack(spacing: 12) {
                        weightStepButton("−", label: "Decrease weight",
                                         identifier: "setEditor.weight.minus") {
                            hasExplicitWeightEntry = true
                            draft.adjustWeight(by: -increment)
                            Haptics.selection()
                        }
                        weightStepButton("+", label: "Increase weight",
                                         identifier: "setEditor.weight.plus") {
                            hasExplicitWeightEntry = true
                            draft.adjustWeight(by: increment)
                            Haptics.selection()
                        }
                    }
                }
            }
            if let keypadError {
                Text(keypadError).cadenceFont(.caption).foregroundStyle(CadenceTheme.warning)
                    .accessibilityIdentifier("setEditor.weight.error")
            }
        }.cadenceCard()
    }
    private var weightValueButton: some View {
        Button { typedWeight = weightText; keypadPresented = true } label: {
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(weightText)
                    .scaledSystemFont(32, relativeTo: .title2, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                Text(config.unit.abbreviation).cadenceFont(.title)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("setEditor.weightValue")
        .accessibilityValue("\(weightText) \(config.unit.abbreviation)")
    }
    private var repsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reps").cadenceFont(.bodySemibold)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    weightStepButton("−", label: "Decrease reps",
                                     identifier: "setEditor.reps.minus") {
                        draft.adjustReps(by: -1)
                        Haptics.selection()
                    }
                    repsValueButton
                    weightStepButton("+", label: "Increase reps",
                                     identifier: "setEditor.reps.plus") {
                        draft.adjustReps(by: 1)
                        Haptics.selection()
                    }
                }
                VStack(spacing: 12) {
                    repsValueButton
                    HStack(spacing: 12) {
                        weightStepButton("−", label: "Decrease reps",
                                         identifier: "setEditor.reps.minus") {
                            draft.adjustReps(by: -1)
                            Haptics.selection()
                        }
                        weightStepButton("+", label: "Increase reps",
                                         identifier: "setEditor.reps.plus") {
                            draft.adjustReps(by: 1)
                            Haptics.selection()
                        }
                    }
                }
            }
        }.cadenceCard()
    }
    private var repsValueButton: some View {
        Button {
            typedReps = "\(draft.reps)"
            repsKeypadPresented = true
        } label: {
            Text("\(draft.reps)")
                .scaledSystemFont(32, relativeTo: .title2, weight: .bold, design: .rounded)
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .frame(minHeight: CadenceTheme.actionMinHeight)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityLabel("\(draft.reps) reps")
        .accessibilityHint("Tap to enter a rep count")
        .accessibilityIdentifier("setEditor.reps.value")
    }
    private var footer: some View {
        CadenceBottomBar {
            Button(action: commitDraft) {
                Text(verbatim: config.isEditing ? String(localized: "Save") : String(localized: "Log set"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            .disabled(draft.hasSubmitted)
            .overlay { if draft.hasSubmitted { ProgressView() } }
            .accessibilityIdentifier(config.isEditing ? "setEditor.save" : "session.set.log")
        }
    }
    private func commitDraft() {
        guard let result = draft.submit() else { return }
        if let kind = CelebrationCuePlayer(celebrationStyle: settings.celebrationStyle)
            .decide(for: .loggedSet(isPersonalBest: isPR))?.kind {
            Haptics.play(kind)
        }
        onSave(SetDraft(weightString: config.nonWeighted ? "0" : weightText,
                        unit: config.unit, reps: result.reps,
                        rpe: result.rpe.map { Int($0) },
                        bodyweight: config.bodyweight, performerID: performerID,
                        repsWereEdited: draft.didEditReps))
    }
    private func weightStepButton(_ title: String, label: LocalizedStringKey,
                                  identifier: String,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .cadenceFont(.title)
                .frame(width: 52, height: 56)
                .background(CadenceTheme.raisedSurface, in: Capsule())
                .overlay(Capsule().strokeBorder(CadenceTheme.separator, lineWidth: 1))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
    private func display(_ value: Double) -> String { value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value).replacingOccurrences(of: "0+$", with: "", options: .regularExpression) }
    private func displayID(_ value: Double) -> String { display(value) }
    private func incrementLabel(_ value: Double) -> String { "\(value >= 10 ? "+" : "±")\(display(value))" }

}
