import Foundation
import Testing
@testable import CadenceFeatures

struct QuickLogPolicyTests {
    private func inputs(targets: [Double?], done: Int, reps: Int = 8, last: Double? = nil,
                        resolved: Double? = nil, warm: Bool = false) -> QuickLogPolicy.Inputs {
        .init(plannedTargetsKg: targets, completedOfKind: done, targetReps: reps,
              lastWorkingWeightKg: last, resolvedDefaultKg: resolved, isWarmup: warm)
    }

    @Test func rampRowKeepsItsOwnTargetEvenAfterAHeavierSet() {
        // 5/3/1-style ramp: set 2 target is 90, last set was 85.
        let a = QuickLogPolicy.action(for: inputs(targets: [80, 90, 100], done: 1, last: 85))
        #expect(a == .logNow(weightKg: 90, reps: 8))
    }

    @Test func flatPlanCarriesForwardADeliberateChange() {
        let a = QuickLogPolicy.action(for: inputs(targets: [80, 80, 80, 80], done: 1, last: 85))
        #expect(a == .logNow(weightKg: 85, reps: 8))
    }

    @Test func warmupNeverInheritsWorkingLoad() {
        let a = QuickLogPolicy.action(for: inputs(targets: [nil], done: 0, last: 80, resolved: 80, warm: true))
        #expect(a == .editFirst)
    }

    @Test func firstWorkingRowAfterWarmupUsesTargetNotWarmupWeight() {
        // Caller passes the last WORKING weight, so the warm-up's 40 kg is absent.
        let a = QuickLogPolicy.action(for: inputs(targets: [80, 80], done: 0, last: nil))
        #expect(a == .logNow(weightKg: 80, reps: 8))
    }

    @Test func partnerWithNoLoadOpensEditorInsteadOfLoggingZero() {
        #expect(QuickLogPolicy.action(for: inputs(targets: [nil, nil], done: 0)) == .editFirst)
    }

    @Test func adHocRowFallsBackToLastSetThenHistory() {
        #expect(QuickLogPolicy.action(for: inputs(targets: [], done: 0, last: 70, resolved: 60))
                == .logNow(weightKg: 70, reps: 8))
        #expect(QuickLogPolicy.action(for: inputs(targets: [], done: 0, resolved: 60))
                == .logNow(weightKg: 60, reps: 8))
    }

    @Test func nonWeightedAndBodyweightLogWithoutALoad() {
        var i = inputs(targets: [], done: 0)
        i.isNonWeighted = true
        #expect(QuickLogPolicy.action(for: i) == .logNow(weightKg: 0, reps: 8))
        var b = inputs(targets: [], done: 0)
        b.isBodyweight = true
        #expect(QuickLogPolicy.action(for: b) == .logNow(weightKg: 0, reps: 8))
    }

    @Test func repsOverrideBeatsTargetForWorkingButNotWarmupRows() {
        var w = inputs(targets: [80], done: 0)
        w.repsOverride = 6
        #expect(QuickLogPolicy.action(for: w) == .logNow(weightKg: 80, reps: 6))
        var u = inputs(targets: [40], done: 0, warm: true)
        u.repsOverride = 6
        #expect(QuickLogPolicy.action(for: u) == .logNow(weightKg: 40, reps: 8))
    }

    @Test func ghostPrefersThisSessionThenLastWorkout() {
        let s = QuickLogPolicy.SetValues(weightKg: 70, reps: 10)
        let h = QuickLogPolicy.SetValues(weightKg: 65, reps: 12)
        #expect(QuickLogPolicy.ghost(lastThisSession: s, lastWorkout: h)?.source == .thisSession)
        #expect(QuickLogPolicy.ghost(lastThisSession: nil, lastWorkout: h)?.values == h)
        #expect(QuickLogPolicy.ghost(lastThisSession: nil, lastWorkout: nil) == nil)
    }

    @Test func handoffIsNotRestButRoundWrapIs() {
        // Me(0) -> Sam(1): hand-off. Alex(2) -> Me(0): full rest. Solo: full rest.
        #expect(PartnerRestPolicy.restSeconds(base: 90, loggedIndex: 0, nextIndex: 1, sameExercise: true) == 0)
        #expect(PartnerRestPolicy.restSeconds(base: 90, loggedIndex: 2, nextIndex: 0, sameExercise: true) == 90)
        #expect(PartnerRestPolicy.restSeconds(base: 90, loggedIndex: 0, nextIndex: 0, sameExercise: true) == 90)
        #expect(PartnerRestPolicy.restSeconds(base: 90, loggedIndex: 0, nextIndex: 1, sameExercise: false) == 90)
        #expect(PartnerRestPolicy.restSeconds(base: 90, loggedIndex: 0, nextIndex: nil, sameExercise: true) == 90)
    }

    @Test func partnerColourIsStableAndDistinct() {
        let ids = (0..<3).map { _ in UUID() }
        let slots = ids.map { PerformerPalette.slot(for: $0, among: ids) }
        #expect(Set(slots).count == 3)
        #expect(PerformerPalette.slot(for: ids[1], among: ids.reversed()) == slots[1])
    }
}
