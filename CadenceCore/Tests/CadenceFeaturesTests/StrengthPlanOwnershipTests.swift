import Foundation
import Testing
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct StrengthPlanOwnershipTests {
    @Test func suggestionScreenLayout() {
        #expect(MuscleCoverageSuggestionLayout.title == "Strength Workout")
        let rows = MuscleCoverageSuggestionLayout.sections
        #expect(rows == [.suggestedExercises])
    }

    @Test func transientEditorContentOrder() {
        #expect(TransientStrengthEditorContent.order == [
            .trainingPartners, .exerciseRows, .volumeSummary,
            .sendToWatch, .addExercise, .startWorkout])
        #expect(TransientStrengthEditorContent.order.last == .startWorkout)
        #expect(TransientStrengthEditorContent.order.dropLast().last == .addExercise)
    }
}
