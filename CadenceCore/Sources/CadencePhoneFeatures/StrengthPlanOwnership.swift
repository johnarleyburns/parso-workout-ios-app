import CadenceFeatures
import Foundation

public enum MuscleCoverageSuggestionLayout {
    public enum Section: Equatable, Sendable { case suggestedExercises }
    public static let title = "Strength Workout"
    public static let sections: [Section] = [.suggestedExercises]
}

public enum TransientStrengthEditorContent {
    public enum Item: Equatable, Sendable {
        case startWorkout, sendToWatch
        case exerciseRows, addExercise
        case trainingPartners, volumeSummary
    }
    /// The plan screen is read-first: exercises, volume, then Add Exercise
    /// directly above Start. Adding an exercise never opens an edit mode.
    public static let order: [Item] = [
        .trainingPartners, .exerciseRows, .volumeSummary,
        .sendToWatch, .addExercise, .startWorkout]
}
