import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The expanded plan line shared by Workout Plan and the live exercise card.
struct WorkoutPlanPrescriptionFormattingTests {

    @Test func loadedPlanShowsWeightAndReps() {
        let sets = [
            PlannedSetPrescription(targetReps: 8, targetWeightKg: 60),
            PlannedSetPrescription(targetReps: 6, targetWeightKg: 62.5)
        ]
        #expect(WorkoutPlanPrescriptionFormatting.line(
            sets, exerciseName: "Bench Press", unit: .kilograms)
                == "60×8  ·  62.5×6")
    }

    @Test func bodyweightPlanReadsBW() {
        let sets = [PlannedSetPrescription(targetReps: 12, targetWeightKg: nil)]
        #expect(WorkoutPlanPrescriptionFormatting.line(
            sets, exerciseName: "Push-Up", unit: .kilograms)
                == "BW×12")
    }

    @Test func loadedMovementWithNoLoadReadsEmDash() {
        let sets = [PlannedSetPrescription(targetReps: 10, targetWeightKg: nil)]
        #expect(WorkoutPlanPrescriptionFormatting.line(
            sets, exerciseName: "Bench Press", unit: .kilograms)
                == "—×10")
    }

    @Test func emptyPlanHasNoLine() {
        #expect(WorkoutPlanPrescriptionFormatting.line(
            [], exerciseName: "Bench Press", unit: .kilograms) == nil)
    }
}
