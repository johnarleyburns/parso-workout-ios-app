import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Builds a saved routine. New and copy modes write a new row; edit mode
/// updates the owner's existing row in place. Save exits without starting;
/// Start saves the current draft first and then hands it to the start flow.
struct CustomRoutineEditorView: View {
    enum Mode {
        case new
        case copy(WorkoutPlan)
        case edit(routineID: UUID, plan: WorkoutPlan)
    }

    private struct DraftItem: Identifiable {
        let id = UUID()
        var movement: String
        var sets: Int
        var reps: Int
        var note: String?
        var loadPercentage: Double?
        var distanceM: Double?
        var loadLb: Double?
        var loadLbFemale: Double?

        init(movement: String, sets: Int = 3, reps: Int = 8,
             note: String? = nil, loadPercentage: Double? = nil,
             distanceM: Double? = nil, loadLb: Double? = nil,
             loadLbFemale: Double? = nil) {
            self.movement = movement
            self.sets = sets
            self.reps = reps
            self.note = note
            self.loadPercentage = loadPercentage
            self.distanceM = distanceM
            self.loadLb = loadLb
            self.loadLbFemale = loadLbFemale
        }

        init(item: PlanItem) {
            self.init(movement: item.movement,
                      sets: max(1, item.targetSets ?? 3),
                      reps: max(1, item.reps ?? 8),
                      note: item.note,
                      loadPercentage: item.loadPercentage,
                      distanceM: item.distanceM,
                      loadLb: item.loadLb,
                      loadLbFemale: item.loadLbFemale)
        }
    }

    let mode: Mode
    let onStart: ((WorkoutPlan) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var summary: String
    @State private var items: [DraftItem]
    @State private var pickerPresented = false
    @State private var saveError: String?

    init(mode: Mode, onStart: ((WorkoutPlan) -> Void)? = nil) {
        self.mode = mode
        self.onStart = onStart
        switch mode {
        case .new:
            _name = State(initialValue: "")
            _summary = State(initialValue: "")
            _items = State(initialValue: [])
        case .copy(let plan):
            _name = State(initialValue: String(localized: "Copy of \(plan.name)"))
            _summary = State(initialValue: plan.notes ?? "")
            _items = State(initialValue: plan.items.map(DraftItem.init(item:)))
        case .edit(_, let plan):
            _name = State(initialValue: plan.name)
            _summary = State(initialValue: plan.notes ?? "")
            _items = State(initialValue: plan.items.map(DraftItem.init(item:)))
        }
    }

    private var sourcePlan: WorkoutPlan? {
        switch mode {
        case .new: return nil
        case .copy(let plan), .edit(_, let plan): return plan
        }
    }

    private var editingID: UUID? {
        if case .edit(let routineID, _) = mode { return routineID }
        return nil
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedSummary: String {
        summary.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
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

                Section("Exercises") {
                    if items.isEmpty {
                        Text("No exercises yet")
                            .foregroundStyle(.secondary)
                    }
                    ForEach($items) { $item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.movement)
                                .font(CadenceType.bodySemibold)
                            Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...12)
                                .accessibilityIdentifier("routineEditor.sets.\(item.id.uuidString)")
                            Stepper("Reps: \(item.reps)", value: $item.reps, in: 1...30)
                                .accessibilityIdentifier("routineEditor.reps.\(item.id.uuidString)")
                        }
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    .onMove { items.move(fromOffsets: $0, toOffset: $1) }

                    Button {
                        pickerPresented = true
                    } label: {
                        Label("Add Exercise", systemImage: "plus")
                    }
                    .accessibilityIdentifier("routineEditor.addExercise")
                }
            }
            .navigationTitle(editingID == nil
                             ? LocalizedStringKey("New Routine")
                             : LocalizedStringKey("Edit Routine"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("routineEditor.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                        .accessibilityIdentifier("routineEditor.edit")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!canSave)
                        .accessibilityIdentifier("routineEditor.save")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let onStart {
                    CadenceActionButton(title: String(localized: "Start"),
                                        systemImage: "play.fill") {
                        start(onStart)
                    }
                    .disabled(!canSave)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
                    .accessibilityIdentifier("routineEditor.start")
                }
            }
            .sheet(isPresented: $pickerPresented) {
                ExercisePickerView(action: .add, directPick: true) { exercise in
                    add(exercise.name)
                }
            }
            .alert("Couldn't save", isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
        .accessibilityIdentifier("routineEditor.root")
    }

    private func add(_ movement: String) {
        guard !items.contains(where: {
            $0.movement.caseInsensitiveCompare(movement) == .orderedSame
        }) else { return }
        items.append(DraftItem(movement: movement))
    }

    private func save() {
        guard persist() != nil else { return }
        Haptics.prAchieved()
        dismiss()
    }

    private func start(_ onStart: @escaping (WorkoutPlan) -> Void) {
        guard let plan = persist() else { return }
        Haptics.prAchieved()
        onStart(plan)
    }

    /// One save path for Save and Start. A failed write leaves the sheet open
    /// with the owner's draft untouched.
    private func persist() -> WorkoutPlan? {
        guard canSave else { return nil }
        let planItems = items.enumerated().map { index, item in
            PlanItem(id: index, movement: item.movement, reps: item.reps,
                     distanceM: item.distanceM, loadLb: item.loadLb,
                     loadLbFemale: item.loadLbFemale, targetSets: item.sets,
                     note: item.note, loadPercentage: item.loadPercentage)
        }
        let plan = CustomRoutineFactory.makePlan(
            name: trimmedName,
            items: planItems,
            scheme: sourcePlan?.scheme ?? .strength,
            flexibleScheme: sourcePlan?.flexibleScheme ?? false,
            notes: trimmedSummary.isEmpty ? nil : trimmedSummary,
            id: editingID ?? UUID())
        do {
            if let editingID {
                let rows = try context.fetch(FetchDescriptor<CustomRoutine>(
                    predicate: #Predicate { $0.id == editingID }))
                if let row = rows.first {
                    try CustomRoutineStore.update(row, with: plan, in: context)
                } else {
                    try CustomRoutineStore.create(plan, id: editingID, in: context)
                }
            } else {
                try CustomRoutineStore.create(plan, in: context)
            }
            return plan
        } catch {
            saveError = error.localizedDescription
            return nil
        }
    }
}
