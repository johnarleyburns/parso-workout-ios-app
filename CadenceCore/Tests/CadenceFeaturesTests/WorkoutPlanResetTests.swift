import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Workout Plan's generated-for-you header is a value-layer decision: the view
/// should only render it from this fact.
struct WorkoutPlanResetTests {

    private func plan(generated: Bool) -> EditablePlan {
        EditablePlan(
            title: "Upper",
            warmupMinutes: 5,
            cooldownMinutes: 0,
            exercises: [
                EditableExercise(name: "Bench Press",
                                 sets: [EditableSet(targetReps: 8, targetWeight: 60)],
                                 notes: ""),
                EditableExercise(name: "Row",
                                 sets: [EditableSet(targetReps: 10, targetWeight: 50)],
                                 notes: "")
            ],
            suggestedWorkoutStyle: generated ? .personalized : nil,
            recommendationRationale: generated ? SuggestedWorkoutRationale(
                whyWorkout: "why",
                exercises: []) : nil)
    }

    @Test func generatedPlanIsIdentifiedByItsGeneratedProvenance() {
        #expect(plan(generated: true).isGenerated)
        #expect(!plan(generated: false).isGenerated)
    }
}
