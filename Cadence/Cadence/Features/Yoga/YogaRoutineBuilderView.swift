import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// The Yoga routine builder. Save persists and leaves without starting; Start
/// routine persists first, then runs the saved plan immediately.
struct YogaRoutineBuilderView: View {
    enum Mode {
        case new
        case copy(YogaRoutinePlan)
        case edit(routineID: UUID, payload: CustomYogaRoutinePayload)
    }

    private struct DraftStep: Identifiable {
        let id: UUID
        var poseID: String
        var holdSeconds: Int
        var side: String
        var cue: String
        var section: String

        init(id: UUID = UUID(), poseID: String, holdSeconds: Int,
             side: String, cue: String, section: String) {
            self.id = id
            self.poseID = poseID
            self.holdSeconds = holdSeconds
            self.side = side
            self.cue = cue
            self.section = section
        }

        init(step: CustomYogaRoutineStep) {
            self.init(id: step.id, poseID: step.poseID, holdSeconds: step.holdSeconds,
                      side: step.side, cue: step.cue, section: step.section)
        }
    }

    let mode: Mode
    let catalog: YogaCatalog
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?
    let onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var title: String
    @State private var summary: String
    @State private var level: String
    @State private var steps: [DraftStep]
    @State private var pickerPresented = false
    @State private var saveError: String?
    @State private var pendingSchedulePropagation: RoutineSchedulePropagationPrompt?
    @State private var startedPlan: YogaRoutinePlan?
    /// Stable routine identity shared by the saved CustomYogaRoutine row and
    /// any schedule payload made directly from a new draft.
    @State private var draftRoutineID: UUID

    init(mode: Mode, catalog: YogaCatalog,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil,
         onFinish: @escaping () -> Void) {
        self.mode = mode
        self.catalog = catalog
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        self.onFinish = onFinish
        switch mode {
        case .new:
            _title = State(initialValue: "")
            _summary = State(initialValue: "")
            _level = State(initialValue: "custom")
            _steps = State(initialValue: [])
            _draftRoutineID = State(initialValue: UUID())
        case .copy(let plan):
            let payload = CustomYogaRoutineFactory.copy(
                plan, title: String(localized: "Copy of \(plan.title)"))
            _title = State(initialValue: payload.title)
            _summary = State(initialValue: payload.summary)
            _level = State(initialValue: payload.level)
            _steps = State(initialValue: payload.steps.map(DraftStep.init(step:)))
            _draftRoutineID = State(initialValue: UUID())
        case .edit(let routineID, let payload):
            _title = State(initialValue: payload.title)
            _summary = State(initialValue: payload.summary)
            _level = State(initialValue: payload.level)
            _steps = State(initialValue: payload.steps.map(DraftStep.init(step:)))
            _draftRoutineID = State(initialValue: routineID)
        }
    }

    private var editingID: UUID? {
        if case .edit(let routineID, _) = mode { return routineID }
        return nil
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedSummary: String {
        summary.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedTitle.isEmpty && !steps.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Morning Flow", text: $title)
                        .accessibilityIdentifier("yogaBuilder.name")
                }

                Section("Description") {
                    TextField("Optional", text: $summary, axis: .vertical)
                        .lineLimit(2...6)
                        .accessibilityIdentifier("yogaBuilder.description")
                }

                Section("Poses") {
                    if steps.isEmpty {
                        Text("No asanas yet")
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    ForEach($steps) { $step in
                        RoutineReorderRow(
                            canMoveUp: steps.first?.id != step.id,
                            canMoveDown: steps.last?.id != step.id,
                            moveUpIdentifier: "yogaBuilder.moveUp.\(step.id.uuidString)",
                            moveDownIdentifier: "yogaBuilder.moveDown.\(step.id.uuidString)",
                            onMoveUp: { moveStep(step.id, by: -1) },
                            onMoveDown: { moveStep(step.id, by: 1) }) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(poseName(step.poseID))
                                    .cadenceFont(.bodySemibold)
                                if let sanskrit = catalog.pose(step.poseID)?.sanskritName,
                                   !sanskrit.isEmpty {
                                    Text(sanskrit)
                                        .cadenceFont(.caption)
                                        .italic()
                                        .foregroundStyle(CadenceTheme.textSecondary)
                                }
                                Stepper(value: $step.holdSeconds, in: 1...600) {
                                    Text("Hold: \(step.holdSeconds) sec")
                                        .monospacedDigit()
                                }
                                .accessibilityIdentifier("yogaBuilder.hold.\(step.id.uuidString)")
                            }
                        }
                    }
                    .onDelete { steps.remove(atOffsets: $0) }

                    LabeledContent("Total", value: "\(max(1, draftTotalSeconds / 60)) min")
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .accessibilityIdentifier("yogaBuilder.total")

                    Button {
                        pickerPresented = true
                    } label: {
                        Label("Add Asana", systemImage: "plus")
                    }
                    .accessibilityIdentifier("yogaBuilder.addAsana")
                }

                if editingID == nil {
                    Section {
                        ScheduleWorkoutSection(
                            title: trimmedTitle.isEmpty
                                ? String(localized: "Yoga") : trimmedTitle,
                            payloadData: schedulePayloadData ?? Data(),
                            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                            defaultDurationMinutes: scheduleDefaultMinutes,
                            hasDurationEstimate: (draftYogaSchedulePlan?.plannedDurationSeconds ?? 0) > 0,
                            initialDate: scheduleOnly ? initialScheduleDate : nil,
                            forcedOn: scheduleOnly,
                            isSaveDisabled: !canSave,
                            beforeSave: { persist() != nil },
                            onSaved: scheduleOnly ? { onScheduled?() } : nil)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(editingID == nil
                             ? LocalizedStringKey("New Routine")
                             : LocalizedStringKey("Edit Routine"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("yogaBuilder.cancel")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !scheduleOnly {
                        CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") { save() }
                            .disabled(!canSave)
                            .accessibilityIdentifier("yogaBuilder.save")
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !scheduleOnly, editingID == nil {
                    CadenceBottomBar {
                        CadenceActionButton(title: String(localized: "Start routine"),
                                            systemImage: "play.fill") {
                            start()
                        }
                        .disabled(!canSave)
                        .accessibilityIdentifier("yogaBuilder.start")
                    }
                }
            }
            .sheet(isPresented: $pickerPresented) {
                YogaPosePickerView(catalog: catalog) { pose in
                    add(pose)
                }
            }
            .alert("Couldn't save", isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(saveError ?? "")
                }
            .routineSchedulePropagationPrompt($pendingSchedulePropagation)
            .fullScreenCover(item: $startedPlan) { plan in
                NavigationStack {
                    YogaRoutinePlayerView(plan: plan, catalog: catalog) {
                        onFinish()
                    }
                }
            }
        }
        .accessibilityIdentifier("yogaBuilder.root")
    }

    private var draftTotalSeconds: Int {
        steps.reduce(0) { $0 + max(1, $1.holdSeconds) }
    }

    private func moveStep(_ id: UUID, by offset: Int) {
        var copy = steps
        moveIdentifiedElement(&copy, id: id, by: offset)
        steps = copy
    }

    private func poseName(_ poseID: String) -> String {
        catalog.pose(poseID)?.text(for: locale.identifier).name
            ?? catalog.pose(poseID)?.englishName
            ?? poseID
    }

    private func add(_ pose: YogaPose) {
        withAnimation(reduceMotion ? nil : .default) {
            steps.append(DraftStep(poseID: pose.id,
                                   holdSeconds: max(1, pose.defaultHoldSeconds),
                                   side: "none",
                                   cue: "",
                                   section: ""))
        }
    }

    private func save() {
        guard canSave else { return }
        do {
            if let editingID {
                let count = try ScheduledWorkoutStore.scheduledInstanceCount(
                    matchingRoutineID: editingID,
                    legacyTitle: editingOriginalTitle,
                    in: context)
                if let request = RoutineSchedulePropagationPolicy.request(
                    forScheduledInstanceCount: count) {
                    pendingSchedulePropagation = RoutineSchedulePropagationPrompt(
                        scheduledInstanceCount: request.scheduledInstanceCount) { choice in
                            completeSave(updateScheduledInstances:
                                RoutineSchedulePropagationPolicy.shouldUpdateSchedules(
                                    for: choice))
                        }
                    return
                }
            }
        } catch {
            saveError = error.localizedDescription
            return
        }
        completeSave(updateScheduledInstances: false)
    }

    private func completeSave(updateScheduledInstances: Bool) {
        guard persist(updateScheduledInstances: updateScheduledInstances) != nil else { return }
        Haptics.prAchieved()
        dismiss()
    }

    private func start() {
        guard let result = persist() else { return }
        Haptics.prAchieved()
        startedPlan = result.plan
    }

    private var editingOriginalTitle: String? {
        if case .edit(_, let payload) = mode { return payload.title }
        return nil
    }

    private var draftYogaSchedulePlan: YogaRoutinePlan? {
        guard !trimmedTitle.isEmpty else { return nil }
        let resolved: [YogaRoutinePlan.Step] = steps.enumerated().compactMap { index, step in
            guard let pose = catalog.pose(step.poseID) else { return nil }
            return YogaRoutinePlan.Step(
                id: index, pose: pose, holdSeconds: max(1, step.holdSeconds),
                side: step.side, cue: step.cue, section: step.section)
        }
        guard !resolved.isEmpty else { return nil }
        return YogaRoutinePlan(
            id: CustomYogaRoutineFactory.planIDPrefix + draftRoutineID.uuidString.lowercased(),
            title: trimmedTitle,
            summary: trimmedSummary,
            level: level.isEmpty ? "custom" : level,
            steps: resolved)
    }

    private var schedulePayloadData: Data? {
        guard let plan = draftYogaSchedulePlan else { return nil }
        return try? ScheduledWorkoutStore.encode(yogaPlan: plan)
    }

    private var scheduleDefaultMinutes: Int {
        ScheduledWorkoutDefaults.yogaMinutes(
            plannedDurationSeconds: draftYogaSchedulePlan?.plannedDurationSeconds ?? 0)
    }

    private func persist(updateScheduledInstances: Bool = false)
    -> (id: UUID, payload: CustomYogaRoutinePayload, plan: YogaRoutinePlan)? {
        guard canSave else { return nil }
        let payload = CustomYogaRoutinePayload(
            title: trimmedTitle,
            summary: trimmedSummary,
            level: level,
            steps: steps.map {
                CustomYogaRoutineStep(id: $0.id, poseID: $0.poseID,
                                      holdSeconds: $0.holdSeconds, side: $0.side,
                                      cue: $0.cue, section: $0.section)
            })
        do {
            let rowID: UUID
            if let editingID {
                let rows = try context.fetch(FetchDescriptor<CustomYogaRoutine>(
                    predicate: #Predicate { $0.id == editingID }))
                if let row = rows.first {
                    try CustomYogaRoutineStore.update(row, with: payload, in: context)
                } else {
                    try CustomYogaRoutineStore.create(payload, id: editingID, in: context)
                }
                rowID = editingID
            } else {
                rowID = try CustomYogaRoutineStore.create(
                    payload, id: draftRoutineID, in: context).id
            }
            let plan = CustomYogaRoutineFactory.plan(id: rowID, payload: payload, catalog: catalog)
            if editingID != nil, updateScheduledInstances,
               let data = try? ScheduledWorkoutStore.encode(yogaPlan: plan) {
                let updated = try ScheduledWorkoutStore.updateSchedules(
                    matchingRoutineID: rowID,
                    legacyTitle: editingOriginalTitle,
                    title: trimmedTitle,
                    payloadData: data,
                    payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                    in: context)
                for id in updated {
                    NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: id)
                }
            }
            return (rowID, payload, plan)
        } catch {
            saveError = error.localizedDescription
            return nil
        }
    }
}

