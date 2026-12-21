import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Value handoff from the routine sheet to the root workout cover. Kept
/// until the sheet's dismissal completes so the cover can never collide with
/// the sheet transition.
struct QuickLiftStartRequest {
    let plan: WorkoutPlan?
    let ladder: [Int]?
}

extension HomeView {
    /// Strength is selection-first: it opens the routine page and starts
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

    func startStrengthRoutines() {
        guard active.liveWorkout.active == nil else {
            showWorkoutConflict = true
            return
        }
        pendingPlan = nil
        startWarmupAfterHRGate = false
        strengthRoutinesPresented = true
    }

    /// Called after the routine sheet has fully dismissed. Starts the chosen
    /// plan (or Empty Routine) without racing the sheet's presentation
    /// transaction, so the active workout cover always appears.
    func launchPendingQuickLiftIfNeeded() {
        if let editable = pendingStrengthStartEditable {
            pendingStrengthStartEditable = nil
            handleEditorStart(editable)
            return
        }
        guard let request = pendingQuickLiftStart else { return }
        pendingQuickLiftStart = nil
        startQuickLift(plan: request.plan, ladder: request.ladder)
    }

    /// Hero exercise shown on Strength start. Uses the existing Today suggestion
    /// when present, otherwise the settled strength preview, otherwise the
    /// existing starter catalog.
    var strengthStartExerciseName: String {
        RedesignStrengthStartPresenter.suggestedExerciseName(
            plan: todaySuggestedPlan,
            preview: displayedCoachProjection.presentation.preview,
            fallbackNames: ExerciseLibrary.starter.prefix(1).map(\.name))
    }

    /// The selection page hands back a concrete plan (or nil for Empty
    /// Routine) plus the rep scheme chosen before the workout. Strength still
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
