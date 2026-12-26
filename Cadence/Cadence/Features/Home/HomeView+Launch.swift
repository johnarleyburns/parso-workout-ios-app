import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Starts a scheduled snapshot through the same reviewed Workout Plan
    /// surface used by custom and Lifts. The schedule remains
    /// `scheduled` until the user actually commits Start Workout; this avoids
    /// manufacturing a session merely because a row was tapped.
    func consumeScheduledWorkoutStart(_ request: ScheduledWorkoutStartRequest) {
        guard active.liveWorkout.active == nil else {
            showWorkoutConflict = true
            return
        }
        scheduledWorkoutBeingStarted = ScheduledWorkoutStartTarget(
            recordID: request.recordID, occurrenceDayKey: "")
        workoutEditorPlan = request.plan
    }

    /// Cardio is picker-first: choose an activity, then its start page.
    func startQuickCardio() {
        guard active.liveWorkout.active == nil else {
            showWorkoutConflict = true
            return
        }
        pendingCardioEstimate = nil
        otherCardioTitle = nil
        cardioTracksGPS = nil
        cardioPickerPresented = true
    }

    /// "Other Cardio" chosen and the shared cardio setup helpers live in
    /// HomeView+CardioStart.swift.

    /// Starts a generated cardio recommendation through the same reviewed
    /// setup/recorder surfaces used by manual cardio starts. A continuous
    /// suggestion opens the timer setup with its recommended duration; an
    /// established interval suggestion uses the existing interval runner.
    func launchSuggestedCardio(_ suggestion: CardioSuggestion) {
        if let id = suggestion.protocolID, let hiit = CadenceCore.HIITProtocol.find(id: id) {
            let plan = hiit.plan
            begin(.interval(IntervalLaunch(plan: plan, saveType: suggestion.type)))
            return
        }

        if suggestion.type == .swim {
            guard acquireCardio(.swim(id: UUID())) else { return }
            swimEntry = .coach
            swimPresented = true
            return
        }

        guard acquireCardio(.timerCardio(id: UUID(), type: suggestion.type)) else { return }
        pendingCardioWarmupMinutes = 0
        pendingCardioCooldownMinutes = 0
        timerCardioSetup = TimerCardioSetup(type: suggestion.type,
                                            suggestedMinutes: suggestion.durationMinutes,
                                            suggestion: suggestion)
    }

    /// Every start goes through here: heart rate connects as it was left on the
    /// start page, then the warm-up or Get Ready, then the workout. Cardio shows
    /// Get Ready inside its own recorder.
    func begin(_ kind: PendingWorkout.Kind) {
        guard active.liveWorkout.active == nil else {
            startsWithWarmup = false
            showWorkoutConflict = true
            return
        }
        let heartRate = HeartRateSources.start(kind.cardioType, model: model, settings: settings, context: context)
        captureHR = heartRate.captureHR
        pendingCardioEstimate = heartRate.estimate
        if startsWithWarmup {
            startsWithWarmup = false
            presentWarmup()
        } else if kind.isStrength {
            pending = PendingWorkout(kind: kind)
        } else {
            launch(kind)
        }
    }
    func launch(_ kind: PendingWorkout.Kind, startCue: WorkoutStartCue = .countdown) {
        guard active.liveWorkout.active == nil else { showWorkoutConflict = true; return }
        switch kind {
        case .strength:
            if let plan = pendingPlan {
                pendingPlan = nil
                startStrengthAfterLease(startCue: startCue) { try? materializePlan(plan) }
            } else { startStrengthAfterLease(startCue: startCue) { try? WorkoutRepository.createSession(title: String(localized: "Workout"), in: context) } }
        case .quickLift(let plan, let ladder):
            launchQuickLift(plan, effectiveLadder: ladder)
        case .plan(let plan, let ladder):
            startStrengthAfterLease(startCue: startCue) { try? WorkoutRepository.startSession(from: plan, repLadder: ladder, in: context) }
        case .reuse(let past):
            startStrengthAfterLease(startCue: startCue) { try? WorkoutRepository.reuseSession(from: past, in: context) }
        case .outdoor(let c):
            guard acquireCardio(.outdoorCardio(id: UUID(), type: c)) else { return }
            outdoorType = c
        case .interval(let l):
            guard acquireCardio(.interval(id: UUID(), type: l.saveType)) else { return }
            var interval = l
            interval.captureHR = captureHR
            intervalLaunch = interval
        case .timer(let c):
            guard acquireCardio(.timerCardio(id: UUID(), type: c)) else { return }
            cardioType = c
        case .swim:
            guard acquireCardio(.swim(id: UUID())) else { return }
            pendingCardioWarmupMinutes = 0
            pendingCardioCooldownMinutes = 0
            swimPresented = true
        case .race(let setup):
            startRace(setup)
        }
    }

    func startStrengthAfterLease(startCue: WorkoutStartCue,
                                         create: () -> WorkoutSession?) {
        let reservedID = model.watchPreflightReservation?.phoneWorkoutSessionID
        let intent = LiveWorkoutStartIntent(kind: .strength(sessionID: reservedID ?? UUID()),
                                             routePayload: "strength",
                                             origin: .finalCommit)
        guard case .granted(let lease) = active.liveWorkout.requestStart(intent: intent,
                                                                            descriptorName: String(localized: "Workout")) else {
            showWorkoutConflict = true
            return
        }
        guard let session = create() else {
            _ = active.liveWorkout.release(lease)
            return
        }
        // Reuse the identity reserved at Watch preflight so the capture binds
        // to this workout and no second identity is ever created.
        if let reservedID { session.id = reservedID }
        guard active.startStrength(session, lease: lease) else {
            _ = active.liveWorkout.release(lease)
            return
        }
        StrengthIntensityEstimate.set(pendingCardioEstimate, for: session.id)
        pendingCardioEstimate = nil
        try? context.save()
        model.adoptWatchPreflight(into: session)
        playStartCue(startCue)
    }

    func acquireCardio(_ kind: LiveWorkoutKind) -> Bool {
        guard active.liveWorkout.active == nil else { showWorkoutConflict = true; return false }
        let name: String
        switch kind {
        case .outdoorCardio(_, let type), .timerCardio(_, let type), .interval(_, let type): name = type.displayName
        case .swim: name = "Swim"
        case .combinedPlan: name = String(localized: "Plan session")
        case .strength: name = String(localized: "Workout")
        }
        let intent = LiveWorkoutStartIntent(kind: kind, routePayload: kindName(kind), origin: .homeStart)
        guard case .granted = active.liveWorkout.requestStart(intent: intent, descriptorName: name) else {
            showWorkoutConflict = true
            return false
        }
        return true
    }

    func kindName(_ kind: LiveWorkoutKind) -> String {
        switch kind {
        case .outdoorCardio(_, let type), .timerCardio(_, let type), .interval(_, let type): return type.rawValue
        case .swim: return "swim"
        case .combinedPlan: return "combined-plan"
        case .strength: return "strength"
        }
    }

    /// Reopens the minimized cardio session into the surface that owns it; that
    /// surface adopts the exact recorder/runner from the parked store.
    func reopenParkedCardio() {
        guard let parked = model.parkedCardio.session else { return }
        switch parked.route {
        case .record: cardioType = parked.type
        case .outdoor: outdoorType = parked.type
        case .swim: swimPresented = true
        case .interval:
            guard let plan = parked.intervalPlan else { return }
            intervalLaunch = IntervalLaunch(
                plan: plan, saveType: parked.type, captureHR: parked.captureHR,
                usesGPS: parked.recorder?.usesGPS ?? false,
                goalMeters: parked.goalMeters,
                customTitle: parked.customTitle,
                recorder: parked.recorder)
        }
    }

    /// Today's affordance for a paused, minimized cardio workout.
    @ViewBuilder
    var parkedCardioBar: some View {
        if let parked = model.parkedCardio.session {
            Button { reopenParkedCardio() } label: {
                Label("Return to \(parked.type.displayName) (paused)", systemImage: "arrow.up.circle.fill")
                    .font(CadenceType.bodySemibold)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal)
            .accessibilityIdentifier("home.parkedCardio")
            .accessibilityLabel("Return to paused \(parked.type.displayName) workout")
            .accessibilityHint("Reopens the paused workout exactly where you left it. Nothing was ended.")
        }
    }

    func releaseCardioWorkout() {
        // A paused, minimized cardio workout keeps its lease, watch session and
        // GPS until the user reopens and ends it — dismissal is only a minimize.
        guard !model.parkedCardio.isParked else { return }
        guard active.strengthSession == nil else { return } // Every cardio dismiss here stops the watch session (2026-08-20 #5).
        cardioTracksGPS = nil
        pendingCardioEstimate = nil
        pendingCardioWarmupMinutes = 0
        pendingCardioCooldownMinutes = 0
        model.stopWatchWorkout(); if let lease = active.liveWorkout.lease { _ = active.liveWorkout.release(lease) }
    }

    func playStartCue(_ cue: WorkoutStartCue) {
        switch cue {
        case .countdown:
            WorkoutCues.startBeepSequence(enabled: settings.workoutSounds)
        case .single:
            WorkoutCues.singleStart(enabled: settings.workoutSounds)
        case .none:
            break
        }
    }

    /// Handles an add-on selection from the post-completion coach card. Encouraged
    /// and neutral options launch directly; warn options show a confirmation dialog.
    func handleAddOn(_ session: CoachSession, _ status: CoachAddOnStatus) {
        switch CoachRouter.addOnAction(status: status) {
        case .launch:
            launchDecision(session)
        case .warn:
            warnAddOn = (session, status)
        }
    }

    /// Launch from the CoachDecision engine. Every trainable recommendation lands
    /// on that workout's setup/settings surface first — never directly into an
    /// active recorder (audio/coach routing plan §D). The recorder begins only
    /// after the user confirms from the setup screen. The pure routing decision
    /// lives in `CoachRouter` (unit-tested); this only performs the UI action.
    func launchDecision(_ session: CoachSession) {
        switch CoachRouter.destination(for: session) {
        case .planEditor(let plan):
            workoutEditorPlan = plan
        case .emptyEditor(let title):
            // Defensive: a strength session with no exercises should never dead-end
            // back to Home (issue 3). Open an empty editor titled from the session.
            let fallback = EditablePlan(
                title: title,
                warmupMinutes: settings.warmupMinutes,
                cooldownMinutes: settings.cooldownMinutes,
                exercises: [])
            workoutEditorPlan = fallback
        case .outdoorCardio(let type):
            startOutdoorWithGoal(type, recommendation: session) // → CardioGoalSheet → recorder
        case .swim:
            swimEntry = .coach
            swimPresented = true                   // SwimRecordView opens to its setup screen
        case .interval(let workoutType):
            intervalType = workoutType             // → IntervalSetupView (protocol picker)
        case .timerCardio(let type, let suggestedMinutes):
            timerCardioSetup = TimerCardioSetup(type: type, suggestedMinutes: suggestedMinutes)
        case .none:
            break
        }
    }

    /// User picked a different cardio modality from the alternatives chooser.
    /// Records the preference so Coach learns, dismisses the sheet, then launches
    /// the chosen session on the next runloop turn — deferring the launch lets the
    /// alternatives sheet finish dismissing before the cardio setup sheet/cover
    /// presents (SwiftUI drops a present that races an in-flight dismiss).
    func chooseAlternative(_ session: CoachSession) {
        let decision = coachDecision
        settings.recordCoachSelection(session, alternatives: [decision.primary] + decision.alternatives)
        showAlternatives = false
        Task { @MainActor in
            await Task.yield()
            launchDecision(session)
        }
    }

    /// "Do a strength workout anyway" (coach-user-control Phase 5): build the
    /// best-fit full-body session and open it in the plan editor for perusal.
    func strengthAnyway() {
        let facts = coachSnapshot.coachFacts.withStepSummary(from: activityTrend)
        guard let plan = EditablePlan.strengthAnyway(
            facts: facts,
            desiredSetsPerExercise: settings.coachSchedulePreferences.desiredSetsPerExercise
        ) else { return }
        workoutEditorPlan = plan
    }

    /// Swap one component of a two-a-day plan: strength → the strength start
    /// surface (Suggest a Workout / presets / reuse); cardio → the full picker.
    func swapComponent(_ session: CoachSession) {
        if session.kind == .strength { strengthDraftPresented = true }
        else { cardioPickerPresented = true }
    }

    func handleEditorStart(_ plan: EditablePlan) {
        pendingPlan = plan
        startsWithWarmup = plan.warmupMinutes > 0
        begin(.strength)
    }
}
