import Testing
import CadenceCore
import CadencePhoneFeatures
import CadenceWorkoutFeatures

/// The Workout Plan row's expanded "Last time" line. It must reuse the same
/// logged-set language as the live set editor: weight + unit, reps, bodyweight
/// as BW, and no fabricated line when there is no prior session.
struct WorkoutPlanHistoryPresentationTests {

    @Test func noPriorSetsProducesNoLine() {
        #expect(WorkoutPlanHistoryPresentation.lastTimeLine(
            PartnerPlanResolver.ExerciseHistory.empty,
            isBodyweight: false,
            unit: .kilograms) == nil)
    }

    @Test func loadedSetsShowWeightUnitAndReps() {
        let history = PartnerPlanResolver.ExerciseHistory(lastSets: [
            .init(weightKg: 60, reps: 8),
            .init(weightKg: 62.5, reps: 6)
        ])
        #expect(WorkoutPlanHistoryPresentation.lastTimeLine(
            history, isBodyweight: false, unit: .kilograms)
                == "60 kg × 8  ·  62.5 kg × 6")
    }

    @Test func bodyweightSetsReadBW() {
        let history = PartnerPlanResolver.ExerciseHistory(lastSets: [
            .init(weightKg: 0, reps: 12),
            .init(weightKg: 0, reps: 10)
        ])
        #expect(WorkoutPlanHistoryPresentation.lastTimeLine(
            history, isBodyweight: true, unit: .kilograms)
                == "BW × 12  ·  BW × 10")
    }

    @Test func bodyweightWithAddedWeightKeepsBWPlusLoad() {
        let history = PartnerPlanResolver.ExerciseHistory(lastSets: [
            .init(weightKg: 10, reps: 8)
        ])
        #expect(WorkoutPlanHistoryPresentation.lastTimeLine(
            history, isBodyweight: true, unit: .kilograms)
                == "BW + 10 kg × 8")
    }

    @Test func missingLoadOnALoadedLiftReadsEmDash() {
        let history = PartnerPlanResolver.ExerciseHistory(lastSets: [
            .init(weightKg: 0, reps: 8)
        ])
        #expect(WorkoutPlanHistoryPresentation.lastTimeLine(
            history, isBodyweight: false, unit: .kilograms)
                == "— × 8")
    }
}
