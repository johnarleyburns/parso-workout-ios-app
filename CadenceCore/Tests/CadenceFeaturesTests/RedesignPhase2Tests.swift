import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Phase 2 of the iPhone/iPad redesign (SPEC §4.6 and §6 phase 2): the
/// behaviour contracts behind the strength set flow. Rendered layout is
/// verified on device; these cover the plate-aware stepper, best-fit cycling,
/// first-time how-to persistence, rest → effort → log ordering, and Undo.
struct RedesignPhase2Tests {
    private let kgPairs: [PlatePairInventory] = [
        PlatePairInventory(weight: Decimal(20), count: 1),
        PlatePairInventory(weight: Decimal(10), count: 1),
        PlatePairInventory(weight: Decimal(5), count: 1),
        PlatePairInventory(weight: Decimal(string: "2.5")!, count: 1)
    ]

    private func kgInventory(confirmed: Bool = true) -> PlateInventory {
        PlateInventory(profileID: "barbell", unit: .kilograms, pairs: kgPairs,
                       confirmed: confirmed, barWeight: Decimal(20))
    }

    // MARK: Plate-aware stepper

    @Test func plateAwareStepperMovesToTheNextLoadableWeightWithInventory() {
        let inventory = kgInventory()
        // Entered plate load 60 kg + 20 kg bar = 80 kg total. With 20, 10, 5,
        // 2.5 pairs available per side, the next loadable total is 85 kg
        // (32.5 kg per side) and the previous is 75 kg (27.5 kg per side).
        #expect(PlateAwareWeightStepper.nextWeight(
            current: 60, direction: 1, unit: .kilograms, isBarbell: true,
            barWeightKg: 20, inventory: inventory) == 65)
        #expect(PlateAwareWeightStepper.nextWeight(
            current: 60, direction: -1, unit: .kilograms, isBarbell: true,
            barWeightKg: 20, inventory: inventory) == 55)
    }

    @Test func plateAwareStepperFallsBackToTheDefaultIncrementWithoutConfirmedInventory() {
        #expect(PlateAwareWeightStepper.nextWeight(
            current: 80, direction: 1, unit: .kilograms, isBarbell: true,
            barWeightKg: 20, inventory: nil) == 82.5)
        #expect(PlateAwareWeightStepper.nextWeight(
            current: 80, direction: -1, unit: .kilograms, isBarbell: true,
            barWeightKg: 20, inventory: kgInventory(confirmed: false)) == 77.5)
        #expect(PlateAwareWeightStepper.nextWeight(
            current: 80, direction: 1, unit: .pounds, isBarbell: false,
            barWeightKg: nil, inventory: nil) == 85)
    }

    @Test func focusDraftStepsWeightAndRepsAndKeepsEnteredUnits() {
        let exerciseID = UUID()
        var draft = StrengthFocusDraft(
            exerciseID: exerciseID, editingSetID: nil,
            weight: 60, reps: 8, hasExplicitWeight: true,
            bodyweight: false, nonWeighted: false, performerID: nil,
            setNumber: 2, setTotal: 3, isBarbell: true,
            barWeightKg: 20, effort: nil, effortMode: .rir, unit: .kilograms)
        draft.adjustWeight(direction: 1, inventory: kgInventory())
        #expect(draft.weight == 65)
        draft.adjustReps(by: 1)
        #expect(draft.reps == 9)
        draft.adjustWeight(direction: -1, inventory: kgInventory())
        #expect(draft.weight == 60)
        // Non-barbell and bodyweight still clamp at zero.
        draft.nonWeighted = true
        draft.weight = 0
        draft.adjustWeight(direction: -1, inventory: nil)
        #expect(draft.weight == 0)
    }

    @Test func keypadEntryValidatesWeightAndReps() {
        var model = StrengthKeypadModel(mode: .weight, entry: "80")
        model.tap(".")
        model.tap("5")
        #expect(model.entry == "80.5")
        #expect(model.weightValue == 80.5)
        model.tap("⌫")
        #expect(model.entry == "80.")
        #expect(model.weightValue == 80)
        model.setEntry(".")
        #expect(model.weightValue == nil)
        model.switchMode(.reps)
        model.setEntry("12")
        #expect(model.repsValue == 12)
        model.setEntry("0")
        #expect(model.repsValue == nil)
        model.setEntry("101")
        #expect(model.repsValue == nil)
    }

    // MARK: Best-fit cycling

    @Test func bestFitCyclerAdvancesToTheNextEligibleSuggestion() throws {
        let candidates = [
            SuggestedExerciseCandidate(id: "a", name: "Push Up", mechanics: .compound,
                                       primaryMuscles: ["chest"]),
            SuggestedExerciseCandidate(id: "b", name: "Bench Press", mechanics: .compound,
                                       primaryMuscles: ["chest"]),
            SuggestedExerciseCandidate(id: "c", name: "Incline Press", mechanics: .compound,
                                       primaryMuscles: ["chest"])
        ]
        let input = SuggestedWorkoutInput(
            completedSetsByMuscle: [:],
            candidates: candidates,
            preferredSetsPerExercise: 3,
            trainingGoal: .hypertrophy)
        var cycler = BestFitSuggestionCycler()
        let first = try #require(cycler.suggestion(input: input, style: .fitness))
        let advanced = cycler.advance(input: input, style: .fitness, after: first)
        let second = try #require(advanced)
        #expect(second.candidateID != first.candidateID)
        #expect(cycler.excludedCandidateIDs.contains(first.candidateID))
        // Cycling through all candidates yields distinct choices and then nil.
        let viewed = [first, second] + cycler.suggestions(input: input, style: .fitness, count: 3)
        #expect(Set(viewed.map(\.candidateID)).count == viewed.count)
        #expect(viewed.count <= candidates.count)
    }

    // MARK: First-time how-to

    @Test func howToSeenStoreMarksSeenPerExerciseAndAuomaticallyOpensOnlyOnce() {
        let defaults = InMemoryDefaultsStore()
        let store = ExerciseHowToSeenStore(defaults: defaults)
        let latID = UUID()
        let benchID = UUID()
        #expect(store.shouldAutoOpen(exerciseID: latID, name: "Lat Pulldown"))
        store.markSeen(exerciseID: latID, name: "Lat Pulldown")
        #expect(store.hasSeen(exerciseID: latID, name: "Lat Pulldown"))
        #expect(!store.shouldAutoOpen(exerciseID: latID, name: "Lat Pulldown"))
        // Another exercise is still fresh.
        #expect(store.shouldAutoOpen(exerciseID: benchID, name: "Bench Press"))
        // A catalog row without an ID falls back to a normalized name key.
        store.markSeen(exerciseID: nil, name: "Custom Move")
        #expect(store.hasSeen(exerciseID: nil, name: " custom move "))
        #expect(ExerciseHowToSeenStore(defaults: InMemoryDefaultsStore())
            .shouldAutoOpen(exerciseID: latID, name: "Lat Pulldown"))
    }

    // MARK: Rest → effort → log ordering + Undo

    @Test func restEffortLogOrderingKeepsEffortOptionalAndUndoRestoresSetPhase() {
        let setID = UUID()
        let exerciseID = UUID()
        var flow = StrengthSetFlowState()
        #expect(flow.phase == .set)
        let phase = flow.logSet(setID: setID, exerciseID: exerciseID,
                                exerciseName: "Bench Press", weightKg: 80, reps: 8,
                                restRunning: true, nextSetNumber: 2, nextSetTotal: 3)
        #expect(phase == .rest)
        #expect(flow.phase == .rest)
        #expect(flow.loggedSet?.setID == setID)
        #expect(flow.loggedSet?.effortRPE == nil)
        // Choosing effort during rest records it on the logged set and never
        // advances the phase.
        flow.selectEffort(.two, mode: .rir)
        #expect(flow.loggedSet?.effortRPE == 8)
        #expect(flow.phase == .rest)
        // Skipping effort is allowed and leaves the committed set intact.
        var skipped = flow
        skipped.skipEffort()
        #expect(skipped.phase == .rest)
        #expect(skipped.loggedSet?.setID == setID)
        #expect(flow.advanceToNextSet() == .set)
        #expect(flow.phase == .set)

        // Undo returns the logged set ID and puts the surface back on the set
        // card; the caller deletes the matching persisted set.
        var undo = StrengthSetFlowState()
        _ = undo.logSet(setID: setID, exerciseID: exerciseID,
                        exerciseName: "Bench Press", weightKg: 80, reps: 8,
                        restRunning: true, nextSetNumber: 2, nextSetTotal: 3)
        #expect(undo.undoLastLog() == setID)
        #expect(undo.phase == .set)
        #expect(undo.loggedSet == nil)
    }

    @Test func restEffortChoicesMapRIRAndRPEAndDefaultToRIR() {
        #expect(RestEffortChoice.choices(for: .rir).map { $0.label(mode: .rir) } == ["3+", "2", "1", "0"])
        #expect(RestEffortChoice.choices(for: .rpe).map { $0.label(mode: .rpe) } == ["7", "8", "9", "10"])
        #expect(RestEffortChoice.threePlus.rpeValue == 7)
        #expect(RestEffortChoice.two.rpeValue == 8)
        #expect(RestEffortChoice.one.rpeValue == 9)
        #expect(RestEffortChoice.zero.rpeValue == 10)
        #expect(RestEffortChoice.choice(forRPE: 8) == .two)
    }

    @Test func logSetWithoutRestReturnsDirectlyToTheSetPhase() {
        var flow = StrengthSetFlowState()
        let phase = flow.logSet(setID: UUID(), exerciseID: UUID(),
                                exerciseName: "Bench Press", weightKg: 80, reps: 8,
                                restRunning: false, nextSetNumber: 1, nextSetTotal: 3)
        #expect(phase == .set)
        #expect(flow.phase == .set)
    }

    // MARK: Plan checklist status

    @Test func planChecklistReportsDoneCurrentAndPlannedStatus() {
        let doneID = UUID(), currentID = UUID(), plannedID = UUID()
        func set(_ id: UUID, weight: Double, reps: Int) -> SessionRenderModel.SetDisplay {
            SessionRenderModel.SetDisplay(
                setID: id, weight: weight, reps: reps, rpe: nil, isWarmup: false,
                kind: .working, usesBodyweight: false, isOwnerSet: true,
                performedBy: nil, isAllTimePR: false)
        }
        func pending(_ index: Int) -> SessionRenderModel.PendingSetDisplay {
            SessionRenderModel.PendingSetDisplay(
                performerID: nil, performerName: "Me", setIndex: index,
                targetReps: 8, targetWeightKg: 80, kind: .working)
        }
        let done = SessionRenderModel.ExerciseContext(
            exerciseID: doneID, name: "Bench Press", sets: [set(UUID(), weight: 80, reps: 8)],
            pendingCount: 0, pendingReps: [], performerContexts: [], pendingSets: [])
        let current = SessionRenderModel.ExerciseContext(
            exerciseID: currentID, name: "Overhead Press", sets: [],
            pendingCount: 3, pendingReps: [8, 8, 8], performerContexts: [],
            pendingSets: [pending(0), pending(1), pending(2)])
        let planned = SessionRenderModel.ExerciseContext(
            exerciseID: plannedID, name: "Barbell Row", sets: [],
            pendingCount: 3, pendingReps: [8, 8, 8], performerContexts: [],
            pendingSets: [pending(0), pending(1), pending(2)])
        let rows = StrengthPlanChecklistPresenter.rows(
            contexts: [done, current, planned], activeExerciseID: currentID)
        #expect(rows.map(\.name) == ["Bench Press", "Overhead Press", "Barbell Row"])
        #expect(rows[0].status == .done)
        #expect(rows[1].status == .current(set: 1, total: 3))
        #expect(rows[2].status == .planned(total: 3))
    }

    #if canImport(SwiftData)
    @Test @MainActor func plannedExerciseOrderFollowsTheSessionPlanOrderForPlanEdit() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let session = try WorkoutRepository.createSession(title: "Plan order", in: context)
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", in: context)
        let press = try WorkoutRepository.findOrCreateExercise(named: "Overhead Press", in: context)
        session.plannedExerciseNames = [press.name, bench.name]
        try context.save()
        let state = SessionRenderModel.build(
            session: session, prRule: .topWeight, formula: .epley,
            allPeople: try WorkoutRepository.allPeople(context),
            plannedExercises: [bench, press])
        #expect(state.contexts.map(\.name) == [press.name, bench.name])
    }
    #endif
}
