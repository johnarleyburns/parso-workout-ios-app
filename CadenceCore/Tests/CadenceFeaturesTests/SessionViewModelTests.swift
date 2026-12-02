#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

@MainActor
struct SessionViewModelTests {

    private func makeContext() throws -> ModelContext {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        return ModelContext(container)
    }

    // MARK: Pure (no store)

    @Test func plannedRepsUsesLadderRung() {
        #expect(SessionViewModel.plannedReps(ladder: [5, 4, 3], setIndex: 1,
                                                    currentSessionReps: [], priorSessionLadders: [],
                                                    lastLoggedReps: nil) == 4)
    }

    @Test func plannedRepsFallsBackToLastLogged() {
        #expect(SessionViewModel.plannedReps(ladder: nil, setIndex: 0,
                                                    currentSessionReps: [], priorSessionLadders: [],
                                                    lastLoggedReps: 8) == 8)
    }

    @Test func plannedRepsDefaultsToFive() {
        #expect(SessionViewModel.plannedReps(ladder: nil, setIndex: 0,
                                                    currentSessionReps: [], priorSessionLadders: [],
                                                    lastLoggedReps: nil) == 5)
    }

    @Test func plannedRepsPatternGuess() {
        // 12-10-8 pattern; two logged this session → set 3 (index 2) guesses 8.
        #expect(SessionViewModel.plannedReps(ladder: nil, setIndex: 2,
                                                    currentSessionReps: [12, 10],
                                                    priorSessionLadders: [[12, 10, 8]],
                                                    lastLoggedReps: 10) == 8)
    }

    @Test func canonicalKgKilograms() {
        #expect(abs(SessionViewModel.canonicalKg(input: "100", unit: .kilograms, plateRounding: false) - 100) <= 0.001)
    }

    @Test func canonicalKgPounds() {
        let kg = SessionViewModel.canonicalKg(input: "100", unit: .pounds, plateRounding: false)
        #expect(abs(kg - WorkoutMath.canonical(100, from: .pounds)) <= 0.001)
    }

    @Test func canonicalKgBadInputIsZero() {
        #expect(SessionViewModel.canonicalKg(input: "abc", unit: .kilograms, plateRounding: false) == 0)
    }

    @Test func exactHistoricalWeightUsesMostRecentSameRepLoadWithoutRounding() {
        let old = SetSample(weight: 77.1107, reps: 6,
                            date: Date(timeIntervalSince1970: 100))
        let latest = SetSample(weight: WorkoutMath.lbToKg(172), reps: 6,
                               date: Date(timeIntervalSince1970: 200))
        let otherReps = SetSample(weight: WorkoutMath.lbToKg(180), reps: 5,
                                  date: Date(timeIntervalSince1970: 300))

        #expect(abs((SessionViewModel.exactHistoricalWeight(targetReps: 6,
                                                   history: [old, latest, otherReps]) ?? 0) - latest.weight) <= 0.0001)
        #expect(abs(SessionViewModel.roundedInferredWeightKg(
                latest.weight, unit: .pounds, basis: .exactHistory) - latest.weight) <= 0.0001)
    }

    // MARK: Store-backed

    @Test func isBodyweight() throws {
        let ctx = try makeContext()
        let bw = Exercise(name: "Pull-up"); bw.equipment = Equipment.bodyweight.rawValue
        let bb = Exercise(name: "Bench"); bb.equipment = Equipment.barbell.rawValue
        ctx.insert(bw); ctx.insert(bb)
        #expect(SessionViewModel.isBodyweight(bw))
        #expect(!SessionViewModel.isBodyweight(bb))
    }

    @Test func effectiveLadderAndPlannedSetCount() throws {
        let ctx = try makeContext()
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        #expect(SessionViewModel.effectiveLadder(session: s) == nil)
        #expect(SessionViewModel.plannedSetCount(session: s) == 0)
        s.plannedRepLadder = [12, 10, 8]
        #expect(SessionViewModel.effectiveLadder(session: s) == [12, 10, 8])
        #expect(SessionViewModel.plannedSetCount(session: s) == 3)
    }

    @Test func ownerPlanContextDoesNotLeakLadderToUnplannedExercise() throws {
        let ctx = try makeContext()
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        // A planned workout whose legacy ladder reflects only the first planned
        // exercise's set scheme.
        s.plannedRepLadder = [6, 6, 6]
        s.plannedPrescriptions = [
            PlannedExercisePrescription(
                exerciseName: "Back Squat",
                sets: [PlannedSetPrescription(targetReps: 6),
                       PlannedSetPrescription(targetReps: 6),
                       PlannedSetPrescription(targetReps: 6)])
        ]

        // An ad-hoc "Add Exercise" movement has no explicit plan entry, so it
        // must fall through to its own history instead of inheriting the ladder.
        let unplanned = SessionViewModel.ownerPlanContext(session: s, exerciseName: "Snatch")
        #expect(unplanned.ownerPlan.isEmpty)
        #expect(unplanned.ownerLadder == nil)

        // A genuinely planned movement keeps both its explicit plan and ladder.
        let planned = SessionViewModel.ownerPlanContext(session: s, exerciseName: "Back Squat")
        #expect(planned.ownerPlan.count == 3)
        #expect(planned.ownerLadder == [6, 6, 6])
    }

    @Test func plannedOnlyNamesExcludesLogged() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", category: .push, in: ctx)
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        s.plannedExerciseNames = ["Bench Press", "Back Squat"]
        ctx.insert(SetEntry(weight: 100, reps: 5, order: 0, completedAt: s.date, session: s, exercise: bench))
        try ctx.save()
        #expect(SessionViewModel.plannedOnlyNames(session: s) == ["Back Squat"])
    }

    @Test func lastSessionWeight() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", category: .push, in: ctx)
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        ctx.insert(SetEntry(weight: 80, reps: 5, order: 0, completedAt: s.date, session: s, exercise: bench))
        ctx.insert(SetEntry(weight: 85, reps: 5, order: 1, completedAt: s.date, session: s, exercise: bench))
        try ctx.save()
        #expect(SessionViewModel.lastSessionWeight(session: s, exercise: bench, performerID: nil) == 85)
    }

    @Test func lastSessionWeightSkipsWarmups() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", category: .push, in: ctx)
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        ctx.insert(SetEntry(weight: 80, reps: 5, order: 0, completedAt: s.date, session: s, exercise: bench))
        ctx.insert(SetEntry(weight: 40, reps: 10, order: 1, isWarmup: true,
                            completedAt: s.date, session: s, exercise: bench))
        try ctx.save()
        #expect(SessionViewModel.lastSessionWeight(session: s, exercise: bench, performerID: nil) == 80)
    }

    @Test func recentExerciseNamesSkipCurrentWorkoutAndDuplicatesAndSortAlphabetically() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", category: .push, in: ctx)
        let row = try WorkoutRepository.findOrCreateExercise(named: "Barbell Row", category: .pull, in: ctx)
        let facePull = try WorkoutRepository.findOrCreateExercise(named: "Face Pull", category: .pull, in: ctx)
        let current = WorkoutSession(title: "Today", date: Date()); ctx.insert(current)
        current.plannedExerciseNames = ["Bench Press"]
        let prior = WorkoutSession(title: "Prior", date: Date().addingTimeInterval(-86_400))
        ctx.insert(prior)
        ctx.insert(SetEntry(weight: 80, reps: 8, order: 0, completedAt: prior.date,
                            session: prior, exercise: bench))
        ctx.insert(SetEntry(weight: 70, reps: 10, order: 1, completedAt: prior.date,
                            session: prior, exercise: row))
        ctx.insert(SetEntry(weight: 20, reps: 15, order: 2, completedAt: prior.date,
                            session: prior, exercise: facePull))
        try ctx.save()
        #expect(SessionViewModel.recentExerciseNames(recentSessions: [prior], excluding: current)
                == ["Barbell Row", "Face Pull"])
    }

    @Test func plannedLastTimeTextsUseTheRecentWindowOffMain() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", category: .push, in: ctx)
        let current = WorkoutSession(title: "Today", date: Date()); ctx.insert(current)
        let prior = WorkoutSession(title: "Prior", date: Date().addingTimeInterval(-86_400))
        ctx.insert(prior)
        ctx.insert(SetEntry(weight: 80, reps: 8, order: 0, completedAt: prior.date,
                            session: prior, exercise: bench))
        try ctx.save()
        let text = SessionViewModel.plannedLastTimeTexts(
            names: ["Bench Press"], recentSessions: [prior],
            excludingID: current.id, unit: .kilograms)
        #expect(text["Bench Press"]?.contains("80 kg × 8") == true)
        #expect(SessionViewModel.recentExerciseNames(
            recentSessions: [prior], excludingID: current.id, limit: 3) == ["Bench Press"])
    }

    @Test func setKindRoundTripsThroughAddAndUpdate() throws {
        let ctx = try makeContext()
        let bench = try WorkoutRepository.findOrCreateExercise(named: "Bench Press", category: .push, in: ctx)
        let session = WorkoutSession(title: "Kinds", date: Date()); ctx.insert(session)
        let drop = try WorkoutRepository.addSet(to: session, exercise: bench, weightKg: 60,
                                                reps: 12, kind: .drop, in: ctx)
        #expect(drop.kind == .drop)
        #expect(!drop.isWarmup)
        try WorkoutRepository.updateSet(drop, kind: .warmup, in: ctx)
        #expect(drop.kind == .warmup)
        #expect(drop.isWarmup)
        try WorkoutRepository.updateSet(drop, kind: .working, in: ctx)
        #expect(drop.kind == .working)
        #expect(!drop.isWarmup)
    }

    @Test func isPrescribedMovement() throws {
        let ctx = try makeContext()
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        s.plannedExerciseNames = ["Back Squat"]
        s.prescribedLoadKg = 100
        #expect(SessionViewModel.isPrescribedMovement("Back Squat", session: s))
        #expect(!SessionViewModel.isPrescribedMovement("Bench Press", session: s))
    }

    @Test func prescriptionNoPlanUsesChosenLadderAndLoad() throws {
        let ctx = try makeContext()
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        s.plannedRepLadder = [5, 5, 5]
        s.plannedExerciseNames = ["Back Squat"]
        s.prescribedLoadKg = 100
        let line = SessionViewModel.prescription(for: "Back Squat", session: s, plan: nil, unit: .kilograms)
        #expect(line != nil)
        #expect(line!.contains("5-5-5 reps"))
        #expect(line!.contains("100"))
    }

    @Test func prescriptionNilWhenNothingPlanned() throws {
        let ctx = try makeContext()
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        #expect(SessionViewModel.prescription(for: "Anything", session: s, plan: nil, unit: .kilograms) == nil)
    }

    @Test func normalizedSetEntryTable() {
        let ropes = Exercise(name: "Battling Ropes")
        let pull = Exercise(name: "Pull-Up"); pull.equipment = Equipment.bodyweight.rawValue
        let bench = Exercise(name: "Bench"); bench.equipment = Equipment.barbell.rawValue
        let cases: [(Exercise, Double, Bool, Double, Bool)] = [
            (ropes, 45, false, 0, false), (ropes, 0, false, 0, false),
            (ropes, 45, true, 0, false),
            (pull, 0, false, 0, true), (pull, 10, true, 10, true),
            (bench, 45, false, 45, false),
        ]
        for (ex, kg, bw, wantKg, wantBW) in cases {
            let r = SessionViewModel.normalizedSetEntry(exercise: ex, requestedWeightKg: kg,
                                                        requestedUsesBodyweight: bw)
            #expect(r.weightKg == wantKg, "\(ex.name)")
            #expect(r.usesBodyweight == wantBW, "\(ex.name)")
        }
    }

    @Test func normalizedBattlingRopeSetsPersistZeroLoad() throws {
        let ctx = try makeContext()
        let s = WorkoutSession(title: "X", date: Date()); ctx.insert(s)
        let ropes = try WorkoutRepository.findOrCreateExercise(named: "Battling Ropes", category: .cardio, in: ctx)
        for _ in 0..<2 {
            let n = SessionViewModel.normalizedSetEntry(exercise: ropes, requestedWeightKg: 45,
                                                        requestedUsesBodyweight: false)
            let set = try WorkoutRepository.addSet(to: s, exercise: ropes, weightKg: n.weightKg, reps: 20,
                                                   rpe: nil, isWarmup: false, usesBodyweight: n.usesBodyweight,
                                                   note: nil, completedAt: Date(), performedBy: nil, in: ctx)
            #expect(set.weight == 0)
            #expect(!set.usesBodyweight)
        }
    }
}
#endif
