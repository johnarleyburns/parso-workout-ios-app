import SwiftUI

/// Root of the Find tab: a discovery surface with a large "Find" title.
/// Exercises open read-only detail; routines are the planning route.
struct FindExercisesView: View {
    var body: some View {
        ExercisePickerView(destination: .find)
    }
}
