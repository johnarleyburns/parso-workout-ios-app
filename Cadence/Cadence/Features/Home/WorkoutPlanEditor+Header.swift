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
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if plan.isGenerated {
                    Text("Workout generated for you")
                        .cadenceFont(.bodySemibold)
                    if plan.recommendationRationale != nil {
                        Button {
                            whyPresented = true
                        } label: {
                            Text("(why?)").underline()
                                .cadenceFont(.bodySemibold)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(CadenceTheme.accentText)
                        .accessibilityIdentifier("editor.planHeaderWhy")
                    }
                } else {
                    Text("Your workout")
                        .cadenceFont(.bodySemibold)
                }
                Spacer(minLength: 12)
                if !plan.exercises.isEmpty {
                    Button("Reset", role: .destructive) {
                        resetPresented = true
                    }
                    .buttonStyle(.plain)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.destructive)
                    .accessibilityIdentifier("editor.reset")
                }
            }
            .foregroundStyle(CadenceTheme.textSecondary)
            .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget, alignment: .leading)
            .accessibilityIdentifier("editor.planHeader")
        }
    }

    /// The most recent prior session's working sets for this movement, in the
    /// same language as the live set editor. The snapshot is rebuilt only when
    /// the plan's movements or history change, never from a row body.
    func lastTimeText(for exercise: EditableExercise) -> String? {
        lastTimeTexts[exercise.id]
    }

    func refreshLastTimeTexts() {
        guard let historyIndex else {
            lastTimeTexts = [:]
            return
        }
        var next: [UUID: String] = [:]
        next.reserveCapacity(plan.exercises.count)
        for exercise in plan.exercises {
            let history = historyIndex.history(forExerciseNamed: exercise.name,
                                               performerID: nil,
                                               people: allPeople)
            next[exercise.id] = WorkoutPlanHistoryPresentation.lastTimeLine(
                history,
                isBodyweight: ExerciseLoading.isBodyweight(named: exercise.name),
                unit: settings.unit)
        }
        lastTimeTexts = next
    }
}
