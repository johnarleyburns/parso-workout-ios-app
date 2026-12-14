import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Manage reusable session templates (FR-1.6).
struct TemplatesView: View {
    let onStart: (EditablePlan) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SessionTemplate.name) private var templates: [SessionTemplate]
    @State private var editorPresented = false

    init(onStart: @escaping (EditablePlan) -> Void = { _ in }) {
        self.onStart = onStart
    }

    var body: some View {
        List {
            if templates.isEmpty {
                ContentUnavailableView("No templates",
                                       systemImage: "square.stack.3d.up",
                                       description: Text("Create a reusable day like “Push Day”."))
            }
            ForEach(templates) { t in
                VStack(alignment: .leading, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t.name).font(CadenceType.bodySemibold)
                        Text(t.orderedExercises.map { $0.exerciseName.localizedExerciseName }.joined(separator: ", "))
                            .font(CadenceType.caption).foregroundStyle(.secondary)
                    }
                    Button {
                        onStart(EditablePlan.from(template: t))
                    } label: {
                        Label("Start Workout", systemImage: "play.fill")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .accessibilityIdentifier("templateRow.start.\(t.name)")
                }
                .accessibilityIdentifier("templateRow.\(t.name)")
                .swipeActions {
                    Button(role: .destructive) {
                        try? WorkoutRepository.deleteTemplate(t, in: context)
                    } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
        .navigationTitle("Saved Workouts")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                CadenceToolbarIconButton(systemImage: "plus", label: "New") { editorPresented = true }
                    .accessibilityIdentifier("templates.new")
            }
            ToolbarItem(placement: .cancellationAction) {
                CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
            }
        }
        .sheet(isPresented: $editorPresented) { TemplateEditorView() }
    }
}

/// Build a template: name + ordered exercises with target sets×reps.
struct TemplateEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var items: [Draft] = []
    @State private var pickerPresented = false

    struct Draft: Identifiable { let id = UUID(); var name: String; var sets: Int; var reps: Int }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Push Day", text: $name)
                        .accessibilityIdentifier("templateEditor.name")
                }
                Section("Exercises") {
                    ForEach($items) { $item in
                        VStack(alignment: .leading) {
                            Text(item.name).font(CadenceType.bodySemibold)
                            Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...12)
                            Stepper("Reps: \(item.reps)", value: $item.reps, in: 1...30)
                        }
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    Button {
                        pickerPresented = true
                    } label: { Label("Add Exercise", systemImage: "plus") }
                        .accessibilityIdentifier("templateEditor.addExercise")
                }
            }
            .navigationTitle("New Template")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || items.isEmpty)
                        .accessibilityIdentifier("templateEditor.save")
                }
            }
            .sheet(isPresented: $pickerPresented) {
                ExercisePickerView { ex in
                    items.append(Draft(name: ex.name, sets: 3, reps: 8))
                }
            }
        }
    }

    private func save() {
        _ = try? WorkoutRepository.createTemplate(
            name: name.trimmingCharacters(in: .whitespaces),
            exercises: items.map { ($0.name, $0.sets, $0.reps) },
            in: context)
        dismiss()
    }
}
