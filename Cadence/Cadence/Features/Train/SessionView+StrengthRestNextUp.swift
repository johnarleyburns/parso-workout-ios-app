import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    /// The next planned working set shown during rest. Uses the upcoming
    /// exercise, not the just-logged one; nil means there is no planned work
    /// left and the surface shows "No more exercises planned".
    func starRestNextExerciseDetail(_ exercise: Exercise) {
        restNextExerciseDetail = exercise
    }

    func strengthRestNextUp() -> (exercise: Exercise, setText: String)? {
        guard let target = nextPlannedTarget,
              let exercise = exerciseForID(target.ctx.exerciseID) else { return nil }
        let number = target.ctx.workingSetNumber(for: target.pending)
        let load = loadText(target.pending, exercise: exercise)
        let base = String(localized: "Set \(number) · \(load) × \(target.pending.targetReps)")
        let performer = nextUpPerformerName(target.pending)
        return (exercise, performer.map { "\($0) · \(base)" } ?? base)
    }
}
