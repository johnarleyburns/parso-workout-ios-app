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

    /// TODAY'S WORKOUT hero on Strength start (SPEC §4.4). It resolves from the
    /// same settled Today hero source: a scheduled strength occurrence first,
    /// otherwise the Coach's strength recommendation. Hidden when today is not
    /// a multi-exercise strength plan.
    var strengthStartTodayWorkout: StrengthStartTodayWorkout? {
        let presentation = displayedCoachProjection.presentation
        var scheduledStrength: StrengthStartScheduledWorkout?
        if presentation.intent == .scheduled,
           case .scheduledOccurrence(let occurrenceID)? = presentation.mainRoute,
           let item = todayScheduledItems().first(where: { $0.occurrenceID == occurrenceID }),
           item.modality == .some(.strength),
           let record = scheduledWorkouts.first(where: { $0.id == item.recordID }),
           let plan = try? ScheduledWorkoutStore.decode(record.payloadData,
                                                         version: record.payloadVersion) {
            scheduledStrength = StrengthStartScheduledWorkout(
                recordID: record.id,
                occurrenceDayKey: item.occurrenceDayKey,
                title: item.title,
                plan: plan)
        }
        return RedesignStrengthStartPresenter.todayWorkout(
            presentation: presentation,
            scheduledStrength: scheduledStrength,
            unit: settings.unit,
            warmupMinutes: settings.warmupMinutes,
            cooldownMinutes: settings.cooldownMinutes)
    }

    /// Starts the complete plan behind Strength start's TODAY'S WORKOUT hero.
    /// The plan is handed through the same pending start boundary as routines,
    /// and a scheduled occurrence keeps its existing started/completed link.
    func startStrengthStartToday(_ workout: StrengthStartTodayWorkout) {
        guard active.liveWorkout.active == nil else {
            showWorkoutConflict = true
            return
        }
        if let recordID = workout.scheduledRecordID {
            scheduledWorkoutBeingStarted = ScheduledWorkoutStartTarget(
                recordID: recordID,
                occurrenceDayKey: workout.occurrenceDayKey)
        } else {
            scheduledWorkoutBeingStarted = nil
        }
        pendingStrengthStartEditable = workout.plan
        quickLiftPresented = false
    }

    /// The selection page hands back a concrete plan (or nil for Empty
    /// Routine) plus the rep scheme chosen before the workout. Like every other
    /// strength start, Connect Heart Rate comes first and the workout follows.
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
        hrGateKind = .quickLift(editable, effectiveLadder)
    }

    /// Creates the chosen routine's workout, carrying the owner's reps from the
    /// first set.
    func launchQuickLift(_ editable: EditablePlan, effectiveLadder: [Int]?) {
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
