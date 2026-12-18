import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Quick Lift is selection-first: it opens the routine page and starts
    /// nothing until the owner picks Empty Routine, a saved custom routine, or
    /// an installed routine.
    func startQuickLift() {
        guard active.liveWorkout.active == nil else {
            showWorkoutConflict = true
            return
        }
        pendingPlan = nil
        startWarmupAfterHRGate = false
        quickLiftPresented = true
    }

    /// The selection page hands back a concrete plan (or nil for Empty
    /// Routine) plus the rep scheme chosen before the workout. Quick Lift still
    /// skips the plan preview and heart-rate gate, but the session now carries
    /// the owner's chosen reps from the first set.
    func startQuickLift(plan: WorkoutPlan?, ladder: [Int]?) {
        guard active.liveWorkout.active == nil else {
            showWorkoutConflict = true
            return
        }
        pendingPlan = nil
        startWarmupAfterHRGate = false
        let editable = plan.map {
            EditablePlan.from(plan: $0, ladder: ladder, unit: settings.unit,
                              warmupMinutes: 0, cooldownMinutes: 0)
        } ?? EditablePlan.empty(warmup: 0, cooldown: 0)
        let effectiveLadder = ladder ?? plan?.repLadder
        startStrengthAfterLease(startCue: .single) {
            guard let session = try? materializePlan(editable) else { return nil }
            if let effectiveLadder, !effectiveLadder.isEmpty {
                session.plannedRepLadder = effectiveLadder
                try? context.save()
            }
            return session
        }
    }
}
