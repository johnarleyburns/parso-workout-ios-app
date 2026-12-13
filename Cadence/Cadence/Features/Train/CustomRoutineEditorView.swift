import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Creates a new saved routine. There is deliberately no editing mode: an
/// existing routine is opened read-only, and "copy" saves a new row instead of
/// changing the routine the user copied.
struct CustomRoutineEditorView: View {
    enum Mode {
        case new
        case copy(WorkoutPlan)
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

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name: String
    @State private var items: [DraftItem]
    @State private var pickerPresented = false
    @State private var saveError: String?

    init(mode: Mode) {
        self.mode = mode
        switch mode {
        case .new:
            _name = State(initialValue: "")
            _items = State(initialValue: [])
        case .copy(let plan):
            _name = State(initialValue: String(localized: "Copy of \(plan.name)"))
            _items = State(initialValue: plan.items.map(DraftItem.init(item:)))
        }
    }

    private var sourcePlan: WorkoutPlan? {
        if case .copy(let plan) = mode { return plan }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Push Day", text: $name)
                        .accessibilityIdentifier("routineEditor.name")
                }

                Section("Exercises") {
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
            .navigationTitle("Routines")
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
                        .disabled(trimmedName.isEmpty || items.isEmpty)
                        .accessibilityIdentifier("routineEditor.save")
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

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func add(_ movement: String) {
        guard !items.contains(where: {
            $0.movement.caseInsensitiveCompare(movement) == .orderedSame
        }) else { return }
        items.append(DraftItem(movement: movement))
    }

    private func save() {
        guard !trimmedName.isEmpty, !items.isEmpty else { return }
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
            notes: sourcePlan?.notes)
        do {
            try CustomRoutineStore.create(plan, in: context)
            Haptics.prAchieved()
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}
