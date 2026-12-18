#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
import CadenceCore

struct SetEntryPresentationTests {
    private func makeContext() throws -> ModelContext {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        return context
    }

    @Test func soloSessionHasNoPhantomPartner() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms)
        model.start(title: "Solo", plannedExerciseNames: ["Bench Press"], createSession: true)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        let card = try #require(model.setCardState)
        #expect(card.lifterText == nil)
        #expect(model.performerOptions.isEmpty)
        #expect(model.currentPerformerName == "Me")
    }

    @Test func partnerSessionExposesOnlyRealLifters() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms)
        model.start(title: "Partner", plannedExerciseNames: ["Bench Press"],
                    initialPartnerNames: ["Sam"], createSession: true)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        #expect(model.performerOptions.map(\.name) == ["Me", "Sam"])
        #expect(try #require(model.setCardState).lifterText == "Me")
        model.selectPerformer(at: 1)
        #expect(try #require(model.setCardState).lifterText == "Sam")
        #expect(model.currentPerformerName == "Sam")
    }

    @Test func plannedOrdinalIsNextOverTotalAndExtraSetsUseCompleted() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms, restDefault: 0)
        let plan = WatchPlanPayload(strength: .init(
            exerciseNames: ["Bench Press"],
            prescriptions: [PlannedExercisePrescription(exerciseName: "Bench Press", sets: [
                PlannedSetPrescription(targetReps: 5),
                PlannedSetPrescription(targetReps: 5)
            ])]))
        model.start(title: "Plan", plannedExerciseNames: ["Bench Press"],
                    planPayload: plan, createSession: true)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        let first = try #require(model.setCardState)
        #expect(first.exerciseProgress.plannedSetCount == 2)
        #expect(first.exerciseProgress.completedSetCount == 0)
        #expect(WatchSetEntryPolicy.ordinal(completedWorkingSets: 0, plannedWorkingSets: 2,
                                            hasKnownTarget: true) == .planned(current: 1, total: 2))
        let extra = WatchSetEntryPolicy.ordinal(completedWorkingSets: 2, plannedWorkingSets: 0,
                                                hasKnownTarget: false)
        #expect(extra == .completed(2))
    }

    @Test func bodyweightFocusesRepsAndWeightedFocusesLoad() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms)
        model.start(title: "BW", plannedExerciseNames: ["Mountain Climbers"], createSession: true)
        let pushUp = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: pushUp)
        let bwCard = try #require(model.setCardState)
        #expect(bwCard.isNonWeighted)
        #expect(WatchSetEntryPolicy.initialFocus(isLoadAvailable: !bwCard.isNonWeighted) == .reps)
        #expect(model.currentWeight == 0)

        let weightedModel = WatchStrengthFlowModel(context: context, unit: .kilograms)
        weightedModel.start(title: "Weighted", plannedExerciseNames: ["Bench Press"], createSession: true)
        let bench = try #require(weightedModel.exerciseList.first?.exercise)
        weightedModel.startLogSet(for: bench)
        let weighted = try #require(weightedModel.setCardState)
        #expect(!weighted.isNonWeighted)
        #expect(WatchSetEntryPolicy.initialFocus(isLoadAvailable: !weighted.isNonWeighted) == .weight)
    }

    @Test func selectingFocusOrPreparingNeverWritesASet() throws {
        let context = try makeContext()
        let model = WatchStrengthFlowModel(context: context, unit: .kilograms)
        model.start(title: "Draft", plannedExerciseNames: ["Bench Press"], createSession: true)
        let exercise = try #require(model.exerciseList.first?.exercise)
        model.startLogSet(for: exercise)
        #expect(model.setCount == 0)
        #expect(model.session?.orderedSets.isEmpty == true)
        _ = WatchSetEntryPolicy.initialFocus(isLoadAvailable: true)
        #expect(model.stage == .keypad(exercise))
        #expect(model.setCount == 0)
        #expect(model.session?.orderedSets.isEmpty == true)
    }

    @Test func crownAndButtonsNeverChangeBeyondExistingBounds() {
        let increment = WeightIncrement(unit: .kilograms)
        #expect(WatchSetEntryPolicy.clampedWeight(1000, to: increment.range) == increment.range.upperBound)
        #expect(WatchSetEntryPolicy.clampedWeight(-1, to: increment.range) == increment.range.lowerBound)
        #expect(WatchSetEntryPolicy.clampedReps(500) == 100)
        #expect(WatchSetEntryPolicy.clampedReps(-3) == 1)
        #expect(WatchSetCardMetricLayout.crownStep(weightFocused: true, nonWeighted: false) == 0.5)
        #expect(WatchSetCardMetricLayout.crownStep(weightFocused: true, nonWeighted: true) == 1)
        #expect(WatchSetCardMetricLayout.crownStep(weightFocused: false, nonWeighted: false) == 1)
    }
}
#endif
