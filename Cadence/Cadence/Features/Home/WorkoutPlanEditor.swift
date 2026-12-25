import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

enum ExercisePickerIntent: Identifiable {
    case add
    case swap(UUID)

    var id: String {
        switch self {
        case .add: return "add"
        case .swap(let id): return "swap.\(id.uuidString)"
        }
    }

    var pickerAction: ExercisePickerView.PickAction {
        switch self {
        case .add: return .add
        case .swap: return .swap
        }
    }
}

struct WorkoutPlanEditor: View {
    @State var plan: EditablePlan
    var suggestedStrength: SuggestedStrengthEditorHooks? = nil
    let onStart: (EditablePlan) -> Void
    /// Supplied only when this plan came from the suggested-workout chooser.
    /// Real report: excluding an exercise from a suggested workout left it
    /// sitting right there in the plan, because excluding only ever changed
    /// *future* suggestion runs. When set, excluding an exercise here
    /// recomputes the whole plan from scratch (not a patch) with that
    /// exercise's candidate removed, for the SAME chosen style, and replaces
    /// `plan` with the result. Every other entry point (a saved routine, a
    /// custom/manual plan) leaves this `nil`, so excluding there keeps the
    /// previous "affects future suggestions only" behavior.
    ///
    /// Takes the plain `ExerciseSuggestionExclusionKey` string rather than
    /// the SwiftData `Exercise` itself — `Exercise` is main-actor model
    /// state, not `Sendable`, and this closure crosses into a background
    /// `Task` to run the (CPU-heavy) regeneration off the main actor.
    var onExcludeAndRegenerate: ((String) async -> EditablePlan?)? = nil

    @Environment(AppSettings.self) var settings
    @Environment(\.modelContext) var modelContext
    @Environment(\.dismiss) private var dismiss
    // Shared with the editor's file-split extensions. Swift access control is
    // file-scoped only for `fileprivate`; `private` prevents the Xcode app
    // target from compiling these extensions even though SwiftPM exercises
    // their underlying core types.
    @Query(sort: \Person.name) var allPeople: [Person]
    @Query(sort: \Exercise.name) var allExercises: [Exercise]
    @State var repStructurePerformer: EditablePerformerPlan?
    @State var showRepStructureInfo = false
    @State var exercisePickerIntent: ExercisePickerIntent?
    @State var didPresentInitialExercisePicker = false

    @State private var restSeconds: Int
    @State private var autoStartRest: Bool
    @State private var preWorkoutCountdown: Int
    @State private var autoEndOnIdle: Bool
    @State private var idleTimeoutMinutes: Int
    @State private var plateRounding: Bool
    @State var settingsPresented = false
    @State var equipmentRestrictionsPresented = false
    @State var equipmentRestrictionToast = false
    @State var historyIndex: WorkoutPlanPartnerHistory.Index?
    /// One presentation snapshot for the row subtitles. Recomputing
    /// `WorkoutPlanPartnerHistory` from every row body made each rep-structure
    /// change rebuild the entire history for the whole plan.
    @State var lastTimeTexts: [UUID: String] = [:]
    /// Movements whose generated reps/loads already came from real history.
    /// Late catalog/history arrivals only fill the names still missing here, so
    /// a manual rep-structure choice is never overwritten.
    @State var seededHistoryNames: Set<String> = []
    @State private var didResolvePartnerPlans = false
    @State var exerciseIndex: [String: Exercise] = [:]
    @State var exclusionExercise: Exercise?
    /// The plan row whose movement was just excluded, so the editor can put a
    /// different suggestion in its place instead of leaving it sitting there.
    @State var exclusionRowID: UUID?
    @State var isRegeneratingAfterExclusion = false
    @State var regenerationFailed = false
    @State var planVolumeState = LiveWorkoutVolumeState()
    @State var planVolumeWeekly: [MuscleGroup: Double] = [:]
    @State var planVolumePerformers: [VolumeSummaryPerformer] = []
    @State var planVolumePerformerStates: [String: LiveWorkoutVolumeState] = [:]
    @State private var planVolumeExpanded = false
    @State var suggestExerciseRequest: SuggestedExerciseRequest?
    @State var detailExercise: Exercise?
    @State var partnersPresented = false
    @State var repsPresented = false
    @State var whyPresented = false
    @State var resetPresented = false
    @State var sendToWatchResultPresented = false
    @State var sendToWatchSucceeded = false
    @Environment(AppModel.self) var model
    @State var suggestExerciseFailed = false
    let allowsStart: Bool
    let startsWithExercisePicker: Bool

    init(plan: EditablePlan, allowsStart: Bool = true,
         onExcludeAndRegenerate: ((String) async -> EditablePlan?)? = nil,
         suggestedStrength: SuggestedStrengthEditorHooks? = nil,
         startWithExercisePicker: Bool = false,
         onStart: @escaping (EditablePlan) -> Void) {
        self.suggestedStrength = suggestedStrength
        self._plan = State(initialValue: plan)
        self.onStart = onStart
        self.onExcludeAndRegenerate = onExcludeAndRegenerate
        self.allowsStart = allowsStart
        self.startsWithExercisePicker = startWithExercisePicker

        let ws = WorkoutSettings.default
        self._restSeconds = State(initialValue: ws.restSeconds)
        self._autoStartRest = State(initialValue: ws.autoStartRest)
        self._preWorkoutCountdown = State(initialValue: ws.preWorkoutCountdown)
        self._autoEndOnIdle = State(initialValue: ws.autoEndOnIdle)
        self._idleTimeoutMinutes = State(initialValue: ws.idleTimeoutMinutes)
        self._plateRounding = State(initialValue: ws.plateRounding)
    }
    var body: some View {
        planSurface.modifier(PlanEquipmentRestrictionPresentation(
            isPresented: $equipmentRestrictionsPresented,
            toast: $equipmentRestrictionToast))
    }

    private var planSurface: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    yourWorkoutHeader
                    LazyVStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                        ForEach(plan.exercises) { exercise in
                            planRow(for: exercise)
                        }
                    }
                    if !plan.exercises.isEmpty {
                        LiveWorkoutVolumeSummary(state: planVolumeState,
                                                 expanded: $planVolumeExpanded,
                                                 presentation: .planned,
                                                 accessibilityPrefix: "plan",
                                                 performers: planVolumePerformers,
                                                 performerStates: planVolumePerformerStates,
                                                 plannedExerciseCount: plannedExerciseCount,
                                                 plannedSetCount: plannedSetCount)
                    }

                    if suggestedStrength != nil {
                        suggestedStrengthActions
                    } else {
                        if allowsStart { sendToWatchButton }
                        if allowsStart { startButton }
                    }
                }
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .onAppear {
            loadSettings()
            _ = try? WorkoutRepository.me(in: modelContext)
            if historyIndex == nil {
                let index = WorkoutPlanPartnerHistory.Index(context: modelContext)
                historyIndex = index
                exerciseIndex = Dictionary(allExercises.map { ($0.name.lowercased(), $0) },
                                           uniquingKeysWith: { first, _ in first })
                refreshLastTimeTexts()
            }
            if !didResolvePartnerPlans {
                if suggestedStrength != nil || plan.suggestedWorkoutStyle != nil {
                    seedSuggestedOwnerDefaults()
                }
                seedPlanWeights()
                resolvePartnerPlans()
                seedPlanWeights()
                didResolvePartnerPlans = true
            }
            refreshPlanVolume()
            refreshPlanWeeklyVolume()
        }
        .onChange(of: plan) { _, _ in refreshPlanVolume() }
        // One bounded retry for a catalog/history that lands just
        // after the first frame. Do NOT refresh on every store notification:
        // re-seeding the plan inside that notification loop made the screen
        // flash and blocked every tap.
        .task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            // Retry only when the first snapshot could not see the catalog yet;
            // rebuilding a populated all-history index caused a second stall.
            if historyIndex == nil
                || (historyIndex?.exerciseCount == 0 && !allExercises.isEmpty) {
                refreshPlanHistory()
            }
        }
        .task { await presentInitialExercisePickerIfNeeded() }
        .navigationTitle("Workout Plan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    if let hooks = suggestedStrength { hooks.onCancel() }
                    dismiss()
                } label: { Image(systemName: "xmark") }
                .accessibilityLabel("Close workout plan")
                .accessibilityIdentifier("editor.close")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    planOverflowMenu
                } label: {
                    Image(systemName: "ellipsis")
                }
                .cadenceStableMenu()
                .accessibilityLabel("Workout plan options")
                .accessibilityIdentifier("editor.menu")
            }
        }
        .alert(sendToWatchSucceeded ? "Sent to your Watch" : "Couldn't send to Watch",
               isPresented: $sendToWatchResultPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(sendToWatchSucceeded
                 ? "Open Cladiron on your Watch and start it from Sent from your phone. It leaves that list once you start it."
                 : "Cladiron couldn't reach a paired Apple Watch with the app installed. Check Settings, then try again.")
        }
        .alert("Reset workout?", isPresented: $resetPresented) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                plan.removeAllExercises()
                lastTimeTexts = [:]
                refreshPlanVolume()
                refreshPlanWeeklyVolume()
            }
        } message: {
            Text("This removes every exercise below. You can then add your own.")
        }
        .sheet(item: $exercisePickerIntent) { intent in
            NavigationStack {
                ExercisePickerView(action: intent.pickerAction, source: {
                    if case .swap(let id) = intent,
                       let name = plan.exercises.first(where: { $0.id == id })?.name {
                        return exerciseIndex[name.lowercased()]
                    }
                    return nil
                }()) { exercise in
                    applyPickedExercise(exercise, for: intent)
                    exercisePickerIntent = nil
                }
            }
        }
        .sheet(item: $detailExercise) { exercise in
            planExerciseDetailSheet(exercise)
        }
        .sheet(isPresented: $partnersPresented) { planPartnersSheet }
        .sheet(isPresented: $repsPresented) { planRepsSheet }
        .sheet(isPresented: $whyPresented) { planWhySheet }
        .sheet(isPresented: $settingsPresented) {
            WorkoutSettingsSheet(
                warmupMinutes: $plan.warmupMinutes,
                cooldownMinutes: $plan.cooldownMinutes,
                restSeconds: $restSeconds,
                autoStartRest: $autoStartRest,
                preWorkoutCountdown: $preWorkoutCountdown,
                autoEndOnIdle: $autoEndOnIdle,
                idleTimeoutMinutes: $idleTimeoutMinutes,
                plateRounding: $plateRounding)
        }
        .sheet(item: $exclusionExercise) { exercise in
            exclusionSheet(for: exercise)
        }
        .sheet(item: $suggestExerciseRequest) { request in
            SuggestExerciseView(request: request,
                                exerciseForName: { name in
                                    exerciseIndex[name.lowercased()]
                                },
                                onAdd: addSuggestedExercise,
                                onFindExercise: {
                                    suggestExerciseRequest = nil
                                    Task { @MainActor in
                                        await Task.yield()
                                        exercisePickerIntent = .add
                                    }
                                })
        }
        .overlay {
            if isRegeneratingAfterExclusion {
                ZStack {
                    Color.black.opacity(0.15).ignoresSafeArea()
                    ProgressView("Rebuilding your Lift…")
                        .padding(20)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityIdentifier("editor.regenerating")
            }
        }
        .alert("Couldn't rebuild this workout", isPresented: $regenerationFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The exercise was excluded from future suggestions, but this plan could not be recalculated. You can still start this workout as-is or close it and choose another.")
        }
        .alert("Couldn't suggest an exercise", isPresented: $suggestExerciseFailed) {
            Button("Find Exercise") {
                Task { @MainActor in
                    await Task.yield()
                    exercisePickerIntent = .add
                }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Exercise data could not be read. You can still pick one from the catalog.")
        }
    }


    @ViewBuilder
    private func exclusionSheet(for exercise: Exercise) -> some View {
        ExerciseSuggestionExclusionSheet(exercise: exercise, onExcluded: {
            finishExclusion(of: exercise)
        })
    }

    /// Excluding from a suggested workout rebuilds that whole plan; every other
    /// plan swaps a new suggestion into the same row instead.
    private func finishExclusion(of exercise: Exercise) {
        let rowID = exclusionRowID
        exclusionRowID = nil
        exclusionExercise = nil
        if onExcludeAndRegenerate != nil {
            regenerateAfterExcluding(exercise)
        } else if let rowID {
            Task { await replaceExcludedExercise(rowID: rowID) }
        }
    }

    /// Regenerates the whole suggested plan from scratch now that `exercise`
    /// is excluded — never a patch that just deletes the row and leaves
    /// whatever gap that opens unaddressed. No-op (and never shown) at any
    /// entry point other than the suggested-workout chooser, since only that
    /// flow supplies `onExcludeAndRegenerate`.
    private func regenerateAfterExcluding(_ exercise: Exercise) {
        guard let onExcludeAndRegenerate else { return }
        let candidateID = ExerciseSuggestionExclusionKey.forExercise(exercise)
        isRegeneratingAfterExclusion = true
        Task {
            let newPlan = await onExcludeAndRegenerate(candidateID)
            isRegeneratingAfterExclusion = false
            guard let newPlan else {
                regenerationFailed = true
                return
            }
            plan = newPlan
            resolvePartnerPlans()
            refreshLastTimeTexts()
        }
    }

    private func loadSettings() {
        let ws = settings.lastStrengthSettings
        restSeconds = ws.restSeconds
        autoStartRest = ws.autoStartRest
        preWorkoutCountdown = settings.preWorkoutCountdown
        autoEndOnIdle = ws.autoEndOnIdle
        idleTimeoutMinutes = ws.idleTimeoutMinutes
        plateRounding = ws.plateRounding
    }

    func saveAndStart() {
        let ws = WorkoutSettings(
            restSeconds: restSeconds,
            autoStartRest: autoStartRest,
            preWorkoutCountdown: preWorkoutCountdown,
            autoEndOnIdle: autoEndOnIdle,
            idleTimeoutMinutes: idleTimeoutMinutes,
            plateRounding: plateRounding,
            gpsHighAccuracy: settings.lastStrengthSettings.gpsHighAccuracy,
            autoPause: settings.lastStrengthSettings.autoPause,
            intervalColorBlind: settings.lastStrengthSettings.intervalColorBlind,
            spokenCues: settings.lastStrengthSettings.spokenCues,
            warmupMinutes: plan.warmupMinutes,
            cooldownMinutes: plan.cooldownMinutes,
            useHRMonitoring: settings.lastStrengthSettings.useHRMonitoring
        )
        settings.lastStrengthSettings = ws

        settings.restSeconds = restSeconds
        settings.autoStartRest = autoStartRest
        settings.preWorkoutCountdown = preWorkoutCountdown
        settings.autoEndOnIdle = autoEndOnIdle
        settings.idleTimeoutMinutes = idleTimeoutMinutes
        settings.plateRounding = plateRounding

        onStart(plan)
    }

}
