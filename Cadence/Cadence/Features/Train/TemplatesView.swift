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
    @State private var selectedTemplateID: UUID?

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
                VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                    Button {
                        selectedTemplateID = t.id
                    } label: {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            HStack(spacing: CadenceTheme.rowGap) {
                                Text(t.name)
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                                if isSelected(t) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(CadenceTheme.accentText)
                                        .accessibilityHidden(true)
                                }
                            }
                            Text(t.orderedExercises.map { $0.exerciseName.localizedExerciseName }.joined(separator: ", "))
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected(t) ? .isSelected : [])

                    startButton(for: t)
                }
                .accessibilityIdentifier("templateRow.\(t.name)")
                .swipeActions {
                    Button(role: .destructive) {
                        try? WorkoutRepository.deleteTemplate(t, in: context)
                    } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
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

    private func isSelected(_ template: SessionTemplate) -> Bool {
        (selectedTemplateID ?? templates.first?.id) == template.id
    }

    @ViewBuilder
    private func startButton(for template: SessionTemplate) -> some View {
        if isSelected(template) {
            Button {
                onStart(EditablePlan.from(template: template))
            } label: {
                Label("Start Workout", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadencePrimaryButtonStyle())
            .accessibilityIdentifier("templateRow.start.\(template.name)")
        } else {
            Button {
                onStart(EditablePlan.from(template: template))
            } label: {
                Label("Start Workout", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .accessibilityIdentifier("templateRow.start.\(template.name)")
        }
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
                        RoutineReorderRow(
                            canMoveUp: items.first?.id != item.id,
                            canMoveDown: items.last?.id != item.id,
                            moveUpIdentifier: "templateEditor.moveUp.\(item.id.uuidString)",
                            moveDownIdentifier: "templateEditor.moveDown.\(item.id.uuidString)",
                            onMoveUp: { moveItem(item.id, by: -1) },
                            onMoveDown: { moveItem(item.id, by: 1) }) {
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text(item.name)
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Stepper("Sets: \(item.sets)", value: $item.sets, in: 1...12)
                                Stepper("Reps: \(item.reps)", value: $item.reps, in: 1...30)
                            }
                            .frame(minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                        }
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    Button {
                        pickerPresented = true
                    } label: { Label("Add Exercise", systemImage: "plus") }
                        .accessibilityIdentifier("templateEditor.addExercise")
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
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

    private func moveItem(_ id: UUID, by offset: Int) {
        var copy = items
        moveIdentifiedElement(&copy, id: id, by: offset)
        items = copy
    }

    private func save() {
        _ = try? WorkoutRepository.createTemplate(
            name: name.trimmingCharacters(in: .whitespaces),
            exercises: items.map { ($0.name, $0.sets, $0.reps) },
            in: context)
        dismiss()
    }
}
