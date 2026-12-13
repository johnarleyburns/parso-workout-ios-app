import SwiftUI
import SwiftData
import CadenceCore

struct CustomExerciseListView: View {
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<Exercise> { $0.isCustom }, sort: \Exercise.name) private var customExercises: [Exercise]
    @Query(filter: #Predicate<Exercise> { !$0.isCustom }, sort: \Exercise.name) private var builtIns: [Exercise]

    @State private var editExercise: Exercise?
    @State private var deleteTarget: Exercise?
    @State private var reassignConfirm = false
    @State private var reassignPicker = false

    private var incomplete: [Exercise] {
        customExercises.filter { $0.primaryMuscles.isEmpty }
    }

    private var complete: [Exercise] {
        customExercises.filter { !$0.primaryMuscles.isEmpty }
    }

    private func bestMatch(for custom: Exercise) -> Exercise? {
        let normalized = ExerciseSearch.normalize(custom.name)
        let candidates = builtIns.filter { ex in
            let exName = ExerciseSearch.normalize(ex.name)
            guard exName != normalized else { return false }
            return exName.contains(normalized) || normalized.contains(exName)
        }
        if candidates.count == 1 { return candidates[0] }
        if candidates.count > 1 {
            return ExerciseSearchIndex(candidates).rank(custom.name).first
        }
        return nil
    }

    var body: some View {
        List {
            if !incomplete.isEmpty {
                Section("Needs Definition — \(incomplete.count) exercises") {
                    ForEach(incomplete) { ex in
                        incompleteRow(for: ex)
                    }
                }
            }

            if !complete.isEmpty {
                Section("Defined — \(complete.count) exercises") {
                    ForEach(complete) { ex in
                        row(for: ex)
                    }
                }
            }

            if customExercises.isEmpty {
                ContentUnavailableView("No Custom Exercises",
                                        systemImage: "figure.strengthtraining.traditional",
                                        description: Text("Create custom exercises from the workout picker."))
            }
        }
        .navigationTitle("Custom Exercises")
        .sheet(item: $editExercise) { exercise in
            CustomExerciseEditView(exercise: exercise) { _ in editExercise = nil }
        }
        // Reassign is a two-step flow (issue 4): first confirm the auto-match, then
        // — only if the user wants a different target — open the full rich picker
        // (search + body-part pills) reused from the workout logger.
        .confirmationDialog(
            reassignConfirmTitle,
            isPresented: $reassignConfirm,
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { target in
            if let match = bestMatch(for: target) {
                Button("Reassign to \(match.name)") {
                    _ = try? WorkoutRepository.reassignAndDeleteExercise(from: target, into: match, in: context)
                    deleteTarget = nil
                }
                .accessibilityIdentifier("reassign.confirm.yes")
            }
            Button("Pick a different exercise") {
                reassignPicker = true
            }
            .accessibilityIdentifier("reassign.confirm.pickDifferent")
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: { target in
            Text("All logged sets of \(target.name) will move to the matched exercise, and \(target.name) will be deleted.")
        }
        .sheet(isPresented: $reassignPicker, onDismiss: { deleteTarget = nil }) {
            if let target = deleteTarget {
                NavigationStack {
                    ExercisePickerView(action: .use) { picked in
                        // Constrain the reassignment target to built-ins — never
                        // reassign one custom exercise into another.
                        guard !picked.isCustom, picked.id != target.id else { return }
                        _ = try? WorkoutRepository.reassignAndDeleteExercise(from: target, into: picked, in: context)
                        reassignPicker = false
                        deleteTarget = nil
                    }
                }
            }
        }
    }

    private var reassignConfirmTitle: String {
        guard let target = deleteTarget, let match = bestMatch(for: target) else {
            return String(localized: "Reassign exercise")
        }
        return String(localized: "Reassigning to \(match.name), proceed?")
    }

    private func incompleteRow(for ex: Exercise) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ex.localizedDisplayName).font(CadenceType.bodyMedium)
                    Text("No muscles set")
                        .font(CadenceType.caption)
                        .foregroundStyle(.orange)
                }
                Spacer()
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(CadenceType.body)
                    .foregroundStyle(.orange)
            }

            if let match = bestMatch(for: ex) {
                HStack {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(CadenceType.caption)
                        .foregroundStyle(.blue)
                    Text("Matches: ")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                    Text(match.localizedDisplayName)
                        .font(CadenceType.captionMedium)
                    Spacer()
                }
                .padding(.top, 2)
            }

            HStack(spacing: 8) {
                Button { editExercise = ex } label: {
                    Label("Define", systemImage: "pencil")
                        .font(CadenceType.captionMedium)
                }
                .buttonStyle(.bordered).controlSize(.small)

                if bestMatch(for: ex) != nil {
                    Button("Reassign") {
                        deleteTarget = ex
                        reassignConfirm = true
                    }
                    .buttonStyle(.bordered).controlSize(.small)
                    .accessibilityIdentifier("reassign.button")
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func row(for ex: Exercise) -> some View {
        Button { editExercise = ex } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ex.localizedDisplayName).font(CadenceType.bodyMedium)

                    HStack(spacing: 6) {
                        if let cat = ex.categoryValue {
                            Text(cat.displayName)
                                .font(CadenceType.captionMedium)
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(categoryColor(cat).opacity(0.15), in: Capsule())
                                .foregroundStyle(categoryColor(cat))
                        }

                        ForEach(Array(MuscleGroup.canonicalize(ex.primaryMuscles).prefix(3)), id: \.self) { part in
                            Text(part.displayName)
                                .font(CadenceType.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func categoryColor(_ cat: ExerciseCategory) -> Color {
        switch cat {
        case .push: return .blue
        case .pull: return .green
        case .legs: return .orange
        case .core: return .purple
        default: return .secondary
        }
    }
}
