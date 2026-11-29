import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The plan-level explanation, Reset action, empty state and last-time lookup.
/// Split out of `WorkoutPlanEditor.swift` to keep the editor under the
/// test-pyramid's 400-LOC cap.
extension WorkoutPlanEditor {
    /// The generated-for-you explanation and the one-tap reset stay above the
    /// exercise list, where they explain what the rows below are.
    var yourWorkoutHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if plan.isGenerated {
                Text("Workout generated for you")
                if plan.recommendationRationale != nil {
                    Button {
                        whyPresented = true
                    } label: {
                        Text("(why?)").underline()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(CadenceTheme.link)
                    .accessibilityIdentifier("editor.planHeaderWhy")
                }
            } else {
                Text("Your workout")
            }
            Spacer(minLength: 12)
            if !plan.exercises.isEmpty {
                Button("Reset", role: .destructive) {
                    resetPresented = true
                }
                .buttonStyle(.plain)
                .fontWeight(.semibold)
                .foregroundStyle(.red)
                .accessibilityIdentifier("editor.reset")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("editor.planHeader")
    }

    var emptyPlanCard: some View {
        Button {
            suggestExercise()
        } label: {
            Label("Add Exercise", systemImage: "plus")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(CadenceTheme.accent)
        .workoutPlanCard()
        .accessibilityIdentifier("editor.emptyPlanAddExercise")
    }

    /// The most recent prior session's working sets for this movement, in the
    /// same language as the live set editor. Nil until history is available or
    /// when the movement has never been trained.
    func lastTimeText(for exercise: EditableExercise) -> String? {
        guard let historyIndex else { return nil }
        let history = historyIndex.history(forExerciseNamed: exercise.name,
                                           performerID: nil,
                                           people: allPeople)
        return WorkoutPlanHistoryPresentation.lastTimeLine(
            history,
            isBodyweight: ExerciseLoading.isBodyweight(named: exercise.name),
            unit: settings.unit)
    }
}
