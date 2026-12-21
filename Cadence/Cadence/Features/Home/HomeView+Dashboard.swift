import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    var dashboardContent: some View {
        AnyView(ZStack {
            dashboardNavigation
            dashboardTransientOverlays
            HomeSurfaceVisibilityObserver { publishCachedDashboard() }
        })
    }

    /// Applies HealthKit display values only when they changed. Unconditional
    /// @State assignments on every load/refresh used to invalidate the whole
    /// Today tree even when HealthKit returned identical step/readiness values.
    func applyLoadedHealth(today loadedToday: DayActivity,
                           trend loadedTrend: [DayActivity],
                           readiness loadedReadiness: [PassiveReadinessSample]) {
        if today != loadedToday { today = loadedToday }
        if activityTrend != loadedTrend { activityTrend = loadedTrend }
        if passiveSamples != loadedReadiness { passiveSamples = loadedReadiness }
        if !passiveSamplesLoaded { passiveSamplesLoaded = true }
    }

    /// Runs once per Home instance. Keeping this off the type-erased navigation
    /// content means a body re-evaluation can never re-enter the launch health
    /// reads or their settling sleep; the flag closes the loop even if a future
    /// wrapper resets task identity.
    func loadInitialHealthData() async {
        guard !initialHealthLoadStarted else { return }
        initialHealthLoadStarted = true
        reloadHomeHistoryRecords()
        let loadedToday = await model.health.todayActivity()
        guard !Task.isCancelled else { initialHealthLoadStarted = false; return }
        await Task.yield()
        let loadedTrend = await model.health.activityTrend(days: 7)
        guard !Task.isCancelled else { initialHealthLoadStarted = false; return }
        await Task.yield()
        let loadedReadiness = await model.health.passiveReadinessSamples(days: 60)
        guard !Task.isCancelled else { initialHealthLoadStarted = false; return }
        applyLoadedHealth(today: loadedToday, trend: loadedTrend, readiness: loadedReadiness)
        try? await Task.sleep(for: .milliseconds(750))
        guard !Task.isCancelled else { initialHealthLoadStarted = false; return }
        await syncCardioFromHealth()
        if !coachInputsSettled { coachInputsSettled = true }
    }

    private var dashboardNavigation: some View {
        AnyView(
            dashboardNavigationRoot
            .refreshable {
                let loadedToday = await model.health.todayActivity()
                let loadedTrend = await model.health.activityTrend(days: 7)
                let loadedReadiness = await model.health.passiveReadinessSamples(days: 60)
                applyLoadedHealth(today: loadedToday, trend: loadedTrend, readiness: loadedReadiness)
                await syncCardioFromHealth(.manualRefresh)
            }
            .sheet(isPresented: $logPickerPresented) {
                LogWorkoutPicker(onSaved: workoutSaved)
            }
            .sheet(isPresented: $readinessPresented) {
                ReadinessCheckInView(existing: todayReadiness)
            }
            .sheet(isPresented: $recoveryOptionsPresented) {
                recoveryOptionsSheet
            }
            .safeAreaInset(edge: .bottom) { parkedCardioBar }
            .sheet(item: $cardioType, onDismiss: releaseCardioWorkout) {
                RecordCardioView(initialType: $0, tracksGPS: cardioTracksGPS,
                                 customTitle: otherCardioTitle, captureHR: captureHR,
                                 estimatedIntensity: pendingCardioEstimate,
                                 showsCoachSays: !quickCardioFlow,
                                 warmupMinutes: pendingCardioWarmupMinutes,
                                 cooldownMinutes: pendingCardioCooldownMinutes,
                                 onSaved: { _ in workoutSaved(); releaseCardioWorkout() })
            }
            .fullScreenCover(item: $outdoorType, onDismiss: releaseCardioWorkout) { OutdoorCardioView(type: $0, customTitle: otherCardioTitle, goalMeters: outdoorGoalMeters, captureHR: captureHR, estimatedIntensity: pendingCardioEstimate, showsCoachSays: !quickCardioFlow, warmupMinutes: pendingCardioWarmupMinutes, cooldownMinutes: pendingCardioCooldownMinutes, onSaved: { _ in workoutSaved(); releaseCardioWorkout() }) }
            .sheet(item: $timerCardioSetup, onDismiss: releaseCardioWorkout) { setup in
                TimerCardioSetupView(type: setup.type, suggestedMinutes: setup.suggestedMinutes,
                                     suggestion: setup.suggestion,
                                     onSaved: { _ in workoutSaved(); releaseCardioWorkout() })
            }
            .sheet(isPresented: $showAlternatives) {
                NavigationStack {
                    CoachAlternativesView(decision: coachDecision,
                                          onSelect: { chooseAlternative($0) },
                                          onOpenCardioPicker: { openFullCardioPicker() })
                }
            }
            // Contribution prompt — Home only, never during a workout or its
            // start sequence (decision: don't interfere with a workout).
            .overlay(alignment: .bottom) {
                HomeContributionToastHost(
                    isPresented: contributions.showToast && contributionPromptAllowed,
                    onSupport: { contributions.dismissToast(); showSupport = true },
                    onLater:   { contributions.dismissToast() },
                    onNever:   { contributions.optOutForever() })
            }
            .sheet(isPresented: $showSupport) {
                NavigationStack {
                    ContributionSupportView(store: contributions.store, showsDoneButton: true)
                }
            }
            .sheet(isPresented: $goalsPresented) {
                NavigationStack {
                    WeeklyGoalsView()
                }
            }
            .sheet(item: $homeCoachIndoorPreview) { alternative in
                HomeRecommendationDetailSheet(
                    recommendation: alternative,
                    timeText: String(localized: "Indoor preview"))
            }
            .alert("Workout already in progress", isPresented: $showWorkoutConflict) {
                if active.strengthSession != nil {
                    Button("Resume") { active.present(); showWorkoutConflict = false }
                        .accessibilityIdentifier("workoutConflict.resume")
                    Button("Cancel Previous Workout…", role: .destructive) {
                        showWorkoutConflict = false
                        confirmCancelPrevious = true
                    }
                    .accessibilityIdentifier("workoutConflict.cancelPrevious")
                } else {
                    Button("Keep Current Workout") { showWorkoutConflict = false }
                        .accessibilityIdentifier("workoutConflict.keepCurrent")
                }
                Button("Not Now", role: .cancel) { showWorkoutConflict = false }
                    .accessibilityIdentifier("workoutConflict.notNow")
            } message: {
                Text(active.liveWorkout.active.map { descriptor in
                    let sets = active.strengthSession?.setsCount ?? 0
                    return sets > 0
                        ? String(localized: "\(descriptor.name) is active with \(sets) logged sets. Resume it or cancel it before starting another workout.")
                        : String(localized: "\(descriptor.name) is active. Resume it or cancel it before starting another workout.")
                } ?? String(localized: "Finish or discard the current workout before starting another."))
            }
            .alert("Discard this workout?", isPresented: $confirmCancelPrevious) {
                Button("Discard Workout", role: .destructive) {
                    guard let session = active.strengthSession else { return }
                    session.deletedAt = Date()
                    try? context.save()
                    active.discardActive()
                    workoutControlsPresented = false
                }
                .accessibilityIdentifier("workoutConflict.confirmCancel")
                Button("Keep Workout", role: .cancel) { }
            } message: {
                Text("This removes the in-progress workout and its \(active.strengthSession?.setsCount ?? 0) logged sets from your active workout. The record is kept in history and can be restored there.")
            }
            // Cardio-min tile (batch 8) → the Start picker filtered to cardio types.
            .sheet(isPresented: $cardioPickerPresented, onDismiss: {
                presentPendingSuggestedWorkout()
                resetAbandonedQuickCardio()
            }) {
                NavigationStack {
                    CardioTypePickerView(
                        onSelect: { type in cardioPickerPresented = false; start(type) },
                        onOther: { description, gps, mode, protocolID in
                            cardioPickerPresented = false
                            startOtherCardio(description: description, gps: gps,
                                             mode: mode, intervalProtocolID: protocolID)
                        })
                }
            }
            // Volume tile (batch 8) → strength start (Quick Start / Warm-Up / Reuse / presets).
            .sheet(isPresented: $strengthDraftPresented, onDismiss: presentPendingSuggestedWorkout) {
                NavigationStack {
                    WorkoutPlanEditor(plan: .empty(warmup: settings.warmupMinutes, cooldown: settings.cooldownMinutes),
                        onStart: { plan in strengthDraftPresented = false; handleEditorStart(plan) })
                }
            }
            // "Suggest a workout" shortcut from Start Workout → Strength → Pick
            // Workout. Reuses the muscle-coverage Fill the Gaps flow.
            .sheet(isPresented: $fillGapsPresented) { fillGapsQuickStart }
            .overlay {
                suggestionGenerationStatus
            }
            .alert("Couldn’t calculate your Lift", isPresented: suggestedWorkoutFailurePresented) {
                Button("Try Again") { suggestedWorkoutFailure = nil; requestSuggestedWorkout(.strength) }
                Button("Choose Manually") {
                    suggestedWorkoutFailure = nil
                    chooseManualWorkout(.strength)
                }
                Button("Cancel", role: .cancel) { suggestedWorkoutFailure = nil }
            } message: {
                Text(suggestedWorkoutFailure ?? "")
            }
            .alert("Couldn’t calculate your cardio workout", isPresented: Binding(
                get: { suggestedCardioFailure != nil },
                set: { if !$0 { suggestedCardioFailure = nil } })) {
                Button("Try Again") {
                    suggestedCardioFailure = nil
                    requestSuggestedWorkout(.cardio)
                }
                Button("Choose Manually") {
                    suggestedCardioFailure = nil
                    chooseManualWorkout(.cardio)
                }
                Button("Cancel", role: .cancel) { suggestedCardioFailure = nil }
            } message: {
                Text(suggestedCardioFailure ?? "")
            }
            .sheet(item: $suggestedCardio) { suggestion in
                NavigationStack {
                    SuggestedCardioPreviewView(
                        suggestion: suggestion,
                        onStart: { selected in
                            suggestedCardio = nil
                            Task { @MainActor in
                                await Task.yield()
                                launchSuggestedCardio(selected)
                            }
                        },

                        onSuggestAnother: { suggestAnotherCardio(skipping: $0) },
                        onExclude: { selected in
                            if let id = selected.protocolID {
                                settings.setHIITProtocolExcluded(id, true)
                            }
                            suggestAnotherCardio(skipping: selected)
                        })
                }
            }
            .sheet(isPresented: $todayCardioReviewPresented) {
                if let suggestion = todayCardio {
                    NavigationStack {
                        SuggestedCardioPreviewView(
                            suggestion: suggestion,
                            onStart: { selected in
                                todayCardioReviewPresented = false
                                Task { @MainActor in
                                    await Task.yield()
                                    launchSuggestedCardio(selected)
                                }
                            },

                            onSuggestAnother: { suggestAnotherTodayCardio($0) })
                    }
                }
            }
            .sheet(item: $suggestedWorkoutPlan, onDismiss: {
                // Swipe-to-dismiss: Start/Schedule/Cancel already cleared the state.
                // Skip when "Suggest another" merely swapped the item.
                if suggestedWorkoutPlan == nil { handleSuggestedStrength(.interactiveDismiss) }
            }) { plan in
                NavigationStack {
                    // View Lift opens read-only first, like
                    // every other plan entry point (Previous Workouts, saved
                    // routines, Progress history); edit controls are reached
                    // via the pencil toggle, not forced up front.
                    WorkoutPlanEditor(
                        plan: plan,
                        suggestedStrength: suggestedStrengthHooks(for: plan)) { startedPlan in
                        suggestedStrengthPreview.editedPlan = startedPlan
                        handleSuggestedStrength(.start)
                    }
                    .id(plan.id)
                }
                .accessibilityIdentifier("suggestedWorkout.plan")
                .onAppear {
                    if suggestedStrengthPreview.plan?.id != plan.id {
                        suggestedStrengthPreview = SuggestedStrengthPreviewState(plan: plan)
                    }
                }
            }
            .sheet(item: $workoutEditorPlan) { plan in
                NavigationStack {
                    WorkoutPlanEditor(plan: plan) { startedPlan in
                        workoutEditorPlan = nil
                        Task { @MainActor in
                            await Task.yield()
                            handleEditorStart(startedPlan)
                        }
                    }
                }
                .accessibilityIdentifier("workoutEditor.plan")
            }
            .sheet(isPresented: $quickLiftPresented, onDismiss: launchPendingQuickLiftIfNeeded) {
                StrengthStartView(
                    suggestedExerciseName: strengthStartExerciseName,
                    setsPerExercise: settings.coachSchedulePreferences.desiredSetsPerExercise,
                    onStartPlan: { plan, ladder in
                        pendingQuickLiftStart = QuickLiftStartRequest(plan: plan, ladder: ladder)
                        quickLiftPresented = false
                    },
                    onStartEditable: { plan in
                        pendingStrengthStartEditable = plan
                        quickLiftPresented = false
                    })
            }
            .sheet(isPresented: $strengthRoutinesPresented,
                   onDismiss: launchPendingQuickLiftIfNeeded) {
                NavigationStack {
                    QuickLiftRoutineView(
                        embedded: true,
                        onStart: { plan, ladder in
                            pendingQuickLiftStart = QuickLiftStartRequest(plan: plan, ladder: ladder)
                            strengthRoutinesPresented = false
                        },
                        onStartEditable: { plan in
                            pendingStrengthStartEditable = plan
                            strengthRoutinesPresented = false
                        })
                }
            }
            .alert("Couldn't open this workout", isPresented: Binding(
                get: { routeFailure != nil },
                set: { if !$0 { routeFailure = nil } })) {
                Button("Try Again") {
                    if let failure = routeFailure { retryRouteFailure(failure) }
                }
                Button("Close", role: .cancel) { routeFailure = nil }
            } message: {
                Text(routeFailure?.message ?? "")
            }
            // Redesigned Cardio start (SPEC §4.8): hero, Steady/Intervals,
            // Activity → All activities, Warm-up, Cool-down, Heart rate, Goal.
            .sheet(item: $cardioGoalFor, onDismiss: handleCardioGoalDismiss) { type in
                CardioGoalSheet(
                    type: type,
                    recommendation: cardioRecommendation,
                    onStartSelection: { selectedType, customTitle, goal, indoors, mode, interval, warmup, cooldown, estimate in
                        startCardioFromStart(type: selectedType, customTitle: customTitle,
                                             goalMeters: goal, indoors: indoors, mode: mode,
                                             interval: interval, warmupMinutes: warmup,
                                             cooldownMinutes: cooldown,
                                             estimatedIntensity: estimate)
                    },
                    onStart: { goal, indoors, mode, protocolID in
                        startCardioSetup(type: type, goalMeters: goal, indoors: indoors,
                                         mode: mode, intervalProtocolID: protocolID)
                    })
            }
            .sheet(item: $intervalType, onDismiss: resetAbandonedQuickCardio) { wType in
                IntervalSetupView(type: wType) { plan in
                    intervalType = nil
                    let useHR = settings.useHRMonitoring
                    let saveType: CardioType = wType == .hiit ? .other : (wType.cardioType ?? .other)
                    let interval = IntervalLaunch(plan: plan, saveType: saveType,
                                                  captureHR: cardioSetupAfterHR ? captureHR : useHR)
                    if cardioSetupAfterHR {
                        cardioSetupAfterHR = false
                        launch(.interval(interval))
                    } else if useHR {
                        // Let the shared gate offer either Bluetooth or Apple
                        // Watch for HIIT/boxing as well as continuous cardio.
                        begin(.interval(interval))
                    } else {
                        intervalLaunch = interval
                    }
                }
            }
            .fullScreenCover(item: $intervalLaunch, onDismiss: releaseCardioWorkout) { launch in
                IntervalView(plan: launch.plan, saveType: launch.saveType,
                             captureHR: launch.captureHR,
                             usesGPS: launch.usesGPS,
                             goalMeters: launch.goalMeters,
                             customTitle: launch.customTitle,
                             recorder: launch.recorder,
                             estimatedIntensity: pendingCardioEstimate,
                             showsCoachSays: !quickCardioFlow,
                             onSaved: { _ in workoutSaved(); releaseCardioWorkout() })
            }
            .fullScreenCover(isPresented: $swimPresented, onDismiss: releaseCardioWorkout) {
                SwimRecordView(estimatedIntensity: pendingCardioEstimate,
                               showsCoachSays: !quickCardioFlow,
                               onSaved: { _ in workoutSaved(); releaseCardioWorkout() })
            }
            .fullScreenCover(isPresented: $yogaHomePresented) {
                NavigationStack {
                    YogaStartView(onFinish: { yogaHomePresented = false })
                }
            }
            .confirmationDialog(
                "This is more load than planned today.",
                isPresented: Binding(
                    get: { warnAddOn != nil },
                    set: { if !$0 { warnAddOn = nil } }
                ),
                presenting: warnAddOn
            ) { item in
                Button("Start anyway") {
                    let session = item.session
                    warnAddOn = nil
                    launchDecision(session)
                }
                Button("Choose easier option", role: .cancel) {
                    warnAddOn = nil
                }
            } message: { _ in
                Text("Recovery may be the limiting factor. You can continue, but keep it easy if performance drops.")
            }
        )
    }
}
