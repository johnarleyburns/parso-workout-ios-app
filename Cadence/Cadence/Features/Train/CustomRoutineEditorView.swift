import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Builds a saved routine; edit mode updates the owner's existing row in place.
struct CustomRoutineEditorView: View {
    enum Mode {
        case new
        case copy(WorkoutPlan)
        case edit(routineID: UUID, plan: WorkoutPlan)
    }

    let mode: Mode
    let onStart: ((WorkoutPlan) -> Void)?
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?

    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) var context
    @Environment(AppSettings.self) var settings
    @State private var name: String
    @State private var summary: String
    @State var items: [CustomRoutineDraftItem]
    @State private var pickerPresented = false
    @State var repLadder: [Int]?
    @State private var repLadderWasSeeded = false
    @State private var repSchemePresented = false
    @State private var suggestExerciseRequest: SuggestedExerciseRequest?
    @State private var suggestExerciseFailed = false
    @State var saveError: String?
    @State var pendingSchedulePropagation: RoutineSchedulePropagationPrompt?
    /// Stable UUID shared by the CustomRoutine row and every schedule payload
    /// made from this editor draft (prevents Find/Calendar identity drift).
    @State var draftRoutineID: UUID

    init(mode: Mode,
         onStart: ((WorkoutPlan) -> Void)? = nil,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil) {
        self.mode = mode
        self.onStart = onStart
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        switch mode {
        case .new:
            _name = State(initialValue: "")
            _summary = State(initialValue: "")
            _items = State(initialValue: [])
            _repLadder = State(initialValue: nil); _draftRoutineID = State(initialValue: UUID())
        case .copy(let plan):
            _name = State(initialValue: String(localized: "Copy of \(plan.name)"))
            _summary = State(initialValue: plan.notes ?? "")
            _items = State(initialValue: plan.items.map(CustomRoutineDraftItem.init(item:)))
            _repLadder = State(initialValue: plan.repLadder
                ?? Self.inferredLadder(for: plan)); _draftRoutineID = State(initialValue: UUID())
        case .edit(let routineID, let plan):
            _name = State(initialValue: plan.name)
            _summary = State(initialValue: plan.notes ?? "")
            _items = State(initialValue: plan.items.map(CustomRoutineDraftItem.init(item:)))
            _repLadder = State(initialValue: plan.repLadder
                ?? Self.inferredLadder(for: plan)); _draftRoutineID = State(initialValue: routineID)
        }
    }

    /// Older custom routines stored only sets/reps; surface a uniform scheme.
    private static func inferredLadder(for plan: WorkoutPlan) -> [Int]? {
        guard !plan.flexibleScheme, !plan.items.isEmpty else { return nil }
        let pairs = plan.items.compactMap { item -> (sets: Int, reps: Int)? in
            guard let sets = item.targetSets, let reps = item.reps,
                  sets > 0, (1...100).contains(reps) else { return nil }
            return (sets, reps)
        }
        guard pairs.count == plan.items.count, let first = pairs.first,
              pairs.allSatisfy({ $0.sets == first.sets && $0.reps == first.reps })
        else { return nil }
        return Array(repeating: first.reps, count: first.sets)
    }
    var sourcePlan: WorkoutPlan? {
        switch mode {
        case .new: return nil
        case .copy(let plan), .edit(_, let plan): return plan
        }
    }
    var editingID: UUID? {
        if case .edit(let routineID, _) = mode { return routineID }
        return nil
    }
    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedSummary: String { summary.trimmingCharacters(in: .whitespacesAndNewlines) }
    var canSave: Bool {
        !trimmedName.isEmpty && !items.isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Push Day", text: $name)
                        .accessibilityIdentifier("routineEditor.name")
                }

                Section("Description") {
                    TextField("Optional", text: $summary, axis: .vertical)
                        .lineLimit(2...6)
                        .accessibilityIdentifier("routineEditor.description")
                }

                Section("Rep Scheme") {
                    Menu {
                        ForEach(RepSchemePreset.all) { preset in
                            Button {
                                applyScheme(preset.ladder)
                            } label: {
                                if repLadder == preset.ladder {
                                    Label(preset.title, systemImage: "checkmark")
                                } else {
                                    Text(preset.title)
                                }
                            }
                        }
                        Divider()
                        Button("Custom…") { repSchemePresented = true }
                        Button("Per exercise") { repLadder = nil }
                    } label: {
                        HStack(spacing: 8) {
                            Label("Rep Scheme", systemImage: "list.number")
                                .foregroundStyle(CadenceTheme.textPrimary)
                            Spacer(minLength: 8)
                            Text(repSchemeSummary)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Image(systemName: "chevron.up.chevron.down")
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .cadenceStableMenu()
                    .accessibilityIdentifier("routineEditor.repScheme")
                    .accessibilityLabel("Rep Scheme")
                    .accessibilityValue(repSchemeSummary)
                }

                Section("Exercises") {
                    if items.isEmpty {
                        Text("No exercises yet")
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    ForEach($items) { $item in
                        RoutineReorderRow(
                            canMoveUp: items.first?.id != item.id,
                            canMoveDown: items.last?.id != item.id,
                            moveUpIdentifier: "routineEditor.moveUp.\(item.id.uuidString)",
                            moveDownIdentifier: "routineEditor.moveDown.\(item.id.uuidString)",
                            onMoveUp: { moveItem(item.id, by: -1) },
                            onMoveDown: { moveItem(item.id, by: 1) }) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.movement)
                                    .cadenceFont(.bodySemibold)
                                if repLadder == nil {
                                    Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...30)
                                        .accessibilityIdentifier("routineEditor.sets.\(item.id.uuidString)")
                                    Stepper("Reps: \(item.reps)", value: $item.reps, in: 1...100)
                                        .accessibilityIdentifier("routineEditor.reps.\(item.id.uuidString)")
                                }
                            }
                        }
                    }
                    .onDelete { items.remove(atOffsets: $0) }

                    Button {
                        pickerPresented = true
                    } label: {
                        Label("Add Exercise", systemImage: "plus")
                    }
                    .accessibilityIdentifier("routineEditor.addExercise")

                    Button {
                        suggestExercise()
                    } label: {
                        Label("Suggest Exercise", systemImage: "wand.and.stars")
                    }
                    .accessibilityIdentifier("routineEditor.suggestExercise")
                }

                if editingID == nil {
                    routineScheduleSection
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
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel",
                                             accessibilityIdentifier: "routineEditor.cancel") {
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !scheduleOnly {
                        CadenceToolbarIconButton(systemImage: "checkmark", label: "Save",
                                                 isEnabled: canSave,
                                                 accessibilityIdentifier: "routineEditor.save") {
                            save()
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !scheduleOnly, editingID == nil, let onStart {
                    CadenceBottomBar {
                        CadenceActionButton(title: String(localized: "Start"),
                                            systemImage: "play.fill") {
                            start(onStart)
                        }
                        .disabled(!canSave)
                        .accessibilityIdentifier("routineEditor.start")
                    }
                }
            }
            .sheet(isPresented: $pickerPresented) {
                ExercisePickerView(action: .add, directPick: true) { exercise in
                    add(exercise.name)
                }
            }
            .sheet(isPresented: $repSchemePresented) {
                RepSchemeSheet(current: repLadder ?? []) { reps in
                    applyScheme(reps)
                }
            }
            .sheet(item: $suggestExerciseRequest) { request in
                SuggestExerciseView(
                    request: request,
                    exerciseForName: { name in exercise(named: name) },
                    onAdd: { suggestion in addSuggestion(suggestion) },
                    onFindExercise: {
                        suggestExerciseRequest = nil
                        Task { @MainActor in
                            await Task.yield()
                            pickerPresented = true
                        }
                    },
                    title: String(localized: "Coach's Exercise"))
            }
            .alert("Couldn't suggest an exercise", isPresented: $suggestExerciseFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Exercise data could not be read. Try again after the catalog finishes loading.")
            }
            .alert("Couldn't save", isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
            .routineSchedulePropagationPrompt($pendingSchedulePropagation)
            .task {
                guard !repLadderWasSeeded, sourcePlan == nil else { return }
                repLadderWasSeeded = true
                let container = context.container
                let loaded = await Task.detached(priority: .utility) {
                    let background = ModelContext(container)
                    let sessions = (try? WorkoutRepository.allSessions(background)) ?? []
                    return WorkoutRepScheme.lastUsed(in: sessions)
                }.value
                guard !Task.isCancelled else { return }
                repLadder = loaded ?? WorkoutRepScheme.fallback
            }
        }
        .accessibilityIdentifier("routineEditor.root")
    }
    private var repSchemeSummary: String {
        guard let reps = repLadder, !reps.isEmpty else {
            return String(localized: "Per exercise")
        }
        return String(localized: "\(reps.count) sets · \(reps.map(String.init).joined(separator: "-")) reps")
    }
    private func moveItem(_ id: UUID, by offset: Int) {
        var copy = items
        moveIdentifiedElement(&copy, id: id, by: offset)
        items = copy
    }

    private func applyScheme(_ reps: [Int]) {
        guard WorkoutRepScheme.isValid(reps) else { return }
        repLadder = reps
        let fallbackReps = reps.last ?? WorkoutRepScheme.fallback.last ?? 8
        for index in items.indices {
            items[index].sets = reps.count
            items[index].reps = fallbackReps
        }
    }
    private func add(_ movement: String) {
        guard !items.contains(where: {
            $0.movement.caseInsensitiveCompare(movement) == .orderedSame
        }) else { return }
        let sets = repLadder?.count ?? 3
        let reps = repLadder?.last ?? 8
        items.append(CustomRoutineDraftItem(movement: movement, sets: sets, reps: reps))
    }
    private func addSuggestion(_ suggestion: SuggestedWorkoutExercise) {
        guard !items.contains(where: {
            $0.movement.caseInsensitiveCompare(suggestion.name) == .orderedSame
        }) else { return }
        items.append(CustomRoutineDraftItem(movement: suggestion.name,
                                            sets: suggestion.plannedSets,
                                            reps: suggestion.repRange.lowerBound))
    }

    private struct SuggestItemSnapshot: Sendable {
        let movement: String
        let sets: Int
        let reps: Int
    }

    private func suggestExercise() {
        let container = context.container
        let trainingGoal = settings.trainingGoal
        let experienceLevel = settings.experienceLevel
        let schedule = settings.coachSchedulePreferences
        let preferredWorkoutStyle = settings.preferredWorkoutStyle
        let allowedEquipmentIDs = settings.allowedEquipmentIDs
        let draft = items.map {
            SuggestItemSnapshot(movement: $0.movement, sets: $0.sets, reps: $0.reps)
        }
        Task { @MainActor in
            let request = await Task.detached(priority: .userInitiated) { () -> SuggestedExerciseRequest? in
                let background = ModelContext(container)
                do {
                    let all = try WorkoutRepository.allExercises(background)
                    let credits = Dictionary(
                        all.map { ($0.name.lowercased(), $0.volumeCredits) },
                        uniquingKeysWith: { first, _ in first })
                    let prescriptions = draft.map { item in
                        PlannedExercisePrescription(
                            exerciseName: item.movement,
                            sets: (0..<max(1, item.sets)).map { _ in
                                PlannedSetPrescription(targetReps: item.reps)
                            })
                    }
                    let allocated = LiveWorkoutVolumeCalculator.plannedTotals(
                        prescriptions, creditsByName: credits)
                        .reduce(into: [String: Double]()) { $0[$1.key.rawValue] = $1.value }
                    return try SuggestedExerciseRequestFactory.make(
                        context: background,
                        trainingGoal: trainingGoal,
                        experienceLevel: experienceLevel,
                        schedule: schedule,
                        preferredWorkoutStyle: preferredWorkoutStyle,
                        allowedEquipmentIDs: allowedEquipmentIDs,
                        style: .personalized,
                        existingExerciseNames: draft.map(\.movement),
                        alreadyAllocatedByMuscle: allocated)
                } catch {
                    return nil
                }
            }.value
            guard !Task.isCancelled else { return }
            if let request {
                suggestExerciseRequest = request
            } else {
                suggestExerciseFailed = true
            }
        }
    }

    private func exercise(named name: String) -> Exercise? {
        ExerciseCatalogSnapshot.exercise(named: name, in: context)
    }

    private func save() {
        startRoutineSaveFlow()
    }

    private func start(_ onStart: @escaping (WorkoutPlan) -> Void) {
        guard let plan = persist() else { return }
        Haptics.prAchieved()
        onStart(plan)
    }

    func normalizedPlan() -> WorkoutPlan? {
        guard canSave else { return nil }
        let activeLadder = repLadder
        let planItems = items.enumerated().map { index, item in
            PlanItem(id: index, movement: item.movement,
                     reps: activeLadder?.last ?? item.reps,
                     distanceM: item.distanceM, loadLb: item.loadLb,
                     loadLbFemale: item.loadLbFemale,
                     targetSets: activeLadder?.count ?? item.sets,
                     note: item.note, loadPercentage: item.loadPercentage)
        }
        return CustomRoutineFactory.makePlan(
            name: trimmedName,
            items: planItems,
            scheme: sourcePlan?.scheme ?? .strength,
            flexibleScheme: activeLadder == nil
                ? (sourcePlan?.flexibleScheme ?? false) : false,
            notes: trimmedSummary.isEmpty ? nil : trimmedSummary,
            repLadder: activeLadder,
            id: draftRoutineID)
    }

}
