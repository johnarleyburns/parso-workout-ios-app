import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Workout Plan's generated-for-you header and Reset action are value-layer
/// decisions: the view should only render them from these facts.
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

    @Test func resetRemovesEveryExerciseButKeepsTheGeneratedExplanation() {
        var plan = plan(generated: true)
        plan.removeAllExercises()

        #expect(plan.exercises.isEmpty)
        #expect(plan.title == "Upper")
        #expect(plan.warmupMinutes == 5)
        #expect(plan.recommendationRationale?.whyWorkout == "why")
        #expect(plan.isGenerated)
    }
}
