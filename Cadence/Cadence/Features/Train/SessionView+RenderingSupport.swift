import SwiftUI
import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
/// Keeps the inline editor's generic view tree out of SessionView's already
/// large result builder. This is intentionally a presentation-only wrapper;
/// all workout mutations remain owned by SessionView.
private struct SessionInlineEditorSheet: View {
    let config: InlineEditorConfig
    let exercise: Exercise
    let wouldBePR: (Double, Int) -> Bool
    let onSave: (SetDraft) -> Void
    let onDelete: (() -> Void)?
    let onCancel: () -> Void
    let onActivity: () -> Void
    let onEffortMode: (WatchEffortMode) -> Void
    let onAddPartner: () -> Void

    var body: some View {
        InlineSetEditorView(
            config: config,
            wouldBePR: wouldBePR,
            onSave: onSave,
            onDelete: onDelete,
            onCancel: onCancel,
            onActivity: onActivity,
            onEffortMode: onEffortMode,
            onAddPartner: onAddPartner)
    }
}
extension SessionView {
    func startWatchIfNeeded() {
        // A saved session can be opened for editing, but that must never be
        // interpreted as consent to start an HKWorkoutSession on the Watch.
        // Only the session currently owned by `ActiveWorkout` is live.
        guard isActiveSession, !isManualLog, model.watchAvailable else { return }
        if case .connected = model.hrm.state, model.hrm.source == .bluetooth { return }

        // Preflight uses the final session ID. Reopening this view must retain that
        // exact capture instead of sending a second start command to the Watch.
        guard !model.watchHRConnection.isCapturing(sessionID: session.id) else { return }

        model.startWatchStrength()
    }
    func handleIdleTimer(_ _: Date) {
        guard isActiveSession else { return }
        sampleHR()
        active.writeHeartbeat()
    }
    func handleSessionDisappear() {
        if isManualLog { cleanupEmptyLog() }
    }
    func handleSessionAppear() {
        // Backstop only (not activity): the app-level coordinator owns expiry.
        if active.reconcileStrengthInactivity(enabled: settings.autoEndOnIdle,
                                              timeoutMinutes: settings.idleTimeoutMinutes) != nil {
            try? context.save()
        }
        if expandedExerciseID == nil {
            expandedExerciseID = initiallyExpandedExerciseID
        }
    }
    func handleExercisePickerSelection(_ exercise: Exercise) {
        let isAlreadyInWorkout = session.exercisesInOrder.contains { $0.id == exercise.id }
        let isAlreadyPlanned = session.plannedExerciseNames.contains(exercise.name)
        if !isAlreadyInWorkout && !isAlreadyPlanned {
            _ = try? WorkoutRepository.addAdHocExercise(exercise, to: session, in: context)
        }
        // Show the new card (and its suggested ghost row) immediately.
        expandedExerciseID = exercise.id
        pendingScrollExerciseID = exercise.id
        recordActivity() // Return to the workout screen; the user adds the set.
    }

    func finishCooldown(_ seconds: Int) {
        session.cooldownSeconds = Double(seconds)
        coolingDown = false
        endWorkout()
    }

    func startCooldown() {
        active.pause()
        coolingDown = true
    }

    /// The end-confirmation dialog or toolbar menu is still dismissing when
    /// its action runs. Give that presentation transaction time to finish so
    /// SwiftUI does not drop the cool-down cover.
    func startCooldownAfterDialog() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            startCooldown()
        }
    }

    func deleteSessionFromConfirmation() {
        let wasActive = active.strengthSession?.id == session.id
        if wasActive {
            active.endStrength()
            active.minimize()
        }
        try? WorkoutRepository.softDeleteSession(session, in: context)
        if !wasActive {
            dismiss()
        }
    }

    func inlineWouldBePR(_ weightKg: Double, reps: Int, exercise: Exercise) -> Bool {
        cache.state.wouldBePR(weightKg: weightKg,
                               reps: reps,
                               isWarmup: false,
                               rule: settings.prRule,
                               formula: settings.formula,
                               for: exercise.id)
    }

    func addPartnerFromInlineEditor() {
        setEditorRoute = nil
        addPartnerPresented = true
    }

    var inlineSetEditorSheetContent: AnyView {
        if let cfg = inlineEditorConfig(), let ex = inlineExercise {
            let prAction: (Double, Int) -> Bool = { kg, reps in
                inlineWouldBePR(kg, reps: reps, exercise: ex)
            }
            let saveAction: (SetDraft) -> Void = { draft in
                recordInlineSet(for: ex, draft: draft)
            }
            let deleteAction: (() -> Void)? = inlineEditingSetID == nil
                ? nil
                : { deleteInlineSet() }
            let effortAction: (WatchEffortMode) -> Void = { mode in
                lastEffortMode = mode
            }
            return AnyView(SessionInlineEditorSheet(
                config: cfg,
                exercise: ex,
                wouldBePR: prAction,
                onSave: saveAction,
                onDelete: deleteAction,
                onCancel: { closeInlineEditor() },
                onActivity: { recordActivity() },
                onEffortMode: effortAction,
                onAddPartner: { addPartnerFromInlineEditor() }))
        } else {
            return AnyView(Color.clear)
        }
    }

    func removeExerciseFromConfirmation() {
        if let ex = exerciseToRemove {
            _ = try? WorkoutRepository.removeExercise(ex, from: session, in: context)
            recordActivity()
        }
        exerciseToRemove = nil
    }

    func setSessionDate(_ date: Date) {
        session.date = date
        try? context.save()
        NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
    }

    func setSessionEndDate(_ date: Date) {
        session.endedAt = date
        try? context.save()
    }

    @ViewBuilder
    func sessionDatePickerSheet() -> some View {
        NavigationStack {
            DatePicker("Workout date", selection: Binding(
                get: { session.date },
                set: { setSessionDate($0) }),
                displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.graphical)
                .padding()
                .navigationTitle("Edit Date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { datePickerPresented = false }
                    }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    func sessionEndDatePickerSheet() -> some View {
        NavigationStack {
            DatePicker("End time", selection: Binding(
                get: { session.endedAt ?? session.date },
                set: { setSessionEndDate($0) }),
                displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.graphical)
                .padding()
                .navigationTitle("Edit End Time")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { endDatePickerPresented = false }
                    }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    func cooldownOverlay() -> some View {
        GuidedPhaseOverlay(
            title: String(localized: "Cool Down"),
            minutes: session.cooldownSeconds > 0 ? Int(session.cooldownSeconds / 60) : settings.cooldownMinutes,
            tint: .teal,
            idPrefix: "cooldown",
            soundsEnabled: settings.workoutSounds,
            // Match Warm Up: the live HR is the hero above the countdown, the
            // pause action is only `||`, and finish is only the stop square.
            emphasis: .liveMetric,
            pauseShowsTitle: false,
            finishTitle: "",
            finishSystemImage: "stop.fill",
            onFinish: finishCooldown,
            // Same live-HR presentation as Warm Up, without the Watch
            // link/reconnect row that belongs on full workout screens.
            liveMetric: AnyView(GuidedPhaseLiveHRView(idPrefix: "cooldown")))
    }

    @ViewBuilder
    var sessionTopOverlay: some View {
        if isActiveSession, active.isPaused {
            // Pause is a whole-surface state, not a tiny header label. The
            // blurred backdrop makes it unmistakable and keeps Resume one tap
            // away even when the dock is below the fold.
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()
                VStack(spacing: 18) {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(.orange)
                    Text("PAUSED")
                        .font(.system(size: 54, weight: .black, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("session.paused.label")
                    Button {
                        togglePause()
                    } label: {
                        Label("Resume", systemImage: "play.fill")
                            .font(.headline)
                            .frame(minWidth: 180, minHeight: 50)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .accessibilityIdentifier("session.paused.resume")
                }
            }
            .transition(.opacity)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("session.pausedOverlay")
        } else if let prMoment {
            ZStack {
                Color.black.opacity(0.12).ignoresSafeArea()
                prMomentCard(prMoment)
                    .padding(.horizontal, 20)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                    .zIndex(2)
            }
        } else if healthSaved {
            Text("Saved to Apple Health")
                .font(.caption)
                .padding(8)
                .cadenceGlass(in: Capsule(), fallback: .thinMaterial)
                .accessibilityIdentifier("session.healthSaved")
        }
    }

    func refreshSession() async {
        let recent = (try? WorkoutRepository.recentSessions(context, limit: 21)) ?? []
        generalRepLadders = SessionRenderModel.generalRepLadders(recentSessions: recent,
                                                                 excluding: session)
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -14, to: Date())
            ?? Date().addingTimeInterval(-14 * 86_400)
        let lastTwoWeeks = (try? WorkoutRepository.sessions(since: recentCutoff, in: context)) ?? []
        // Two weeks is the user's actual exercise pool; show all of it rather
        // than only the newest three, still in alphabetical order.
        recentExerciseNames = SessionViewModel.recentExerciseNames(recentSessions: lastTwoWeeks,
                                                                    excluding: session,
                                                                    limit: 24)
        plannedExerciseIndex = indexedPlannedExercises()
        refreshLiveVolume()
        cache.refresh(signature: refreshSignature) {
            SessionRenderModel.build(session: session, prRule: settings.prRule,
                                     formula: settings.formula, allPeople: allPeople,
                                     recentSessions: recent)
        }
        updateLiveActivityNextSet()
        if expandedExerciseID == nil {
            expandedExerciseID = initiallyExpandedExerciseID
        }
        if let target = pendingScrollExerciseID,
           cache.state.contexts.contains(where: { $0.exerciseID == target }) {
            pendingScrollExerciseID = nil
            expandedExerciseID = target
            scrollTarget = target
        }
    }

    @ViewBuilder
    var sessionScrollSurface: some View {
        ScrollViewReader { proxy in
            ScrollView { scrollContent }
                // Saving a set returns here with that exercise expanded and pulled
                // to the top of the screen, so the next set is always what you are
                // looking at (field test 2026-08-19 #6).
                .onChange(of: scrollTarget) { _, target in handleScrollTarget(target, proxy: proxy) }
        }
    }

    func handleScrollTarget(_ target: UUID?, proxy: ScrollViewProxy) {
        guard let target else { return }
        if reduceMotion {
            proxy.scrollTo(target, anchor: .top)
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo(target, anchor: .top)
            }
        }
        scrollTarget = nil
    }

    func handleLiveActivityRequest(_ note: Notification) {
        guard isActiveSession else { return }
        guard let request = note.object as? CadencePlatformRequestStore.LiveActivityRequest else { return }
        applyLiveActivityAction(request.action, token: request.token)
    }


    func compactSummary(for ctx: SessionRenderModel.ExerciseContext) -> String {
        SessionRenderModel.compactSummary(context: ctx, unit: settings.unit)
    }

    @ViewBuilder
    func suggestedExerciseSheet(_ request: SuggestedExerciseRequest) -> some View {
        SuggestExerciseView(request: request,
                            exerciseForName: { name in
                                plannedExerciseIndex[name] ?? exerciseForName(named: name)
                            },
                            onAdd: addSuggestedExercise,
                            title: String(localized: "Coach's Exercise"))
    }
}


struct SuggestionFailureAlertModifier: ViewModifier {
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.alert("Couldn't suggest an exercise", isPresented: $isPresented) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Exercise data could not be read. Try again after the catalog finishes loading.")
        }
    }
}

struct SessionDeleteConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onDelete: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Delete this workout?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete)
                .accessibilityIdentifier("session.deleteConfirm")
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("All sets and exercises in this session will be removed. You can restore it from History → View Deleted.")
        }
    }
}

struct ExerciseRemovalConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onRemove: () -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog("Remove this exercise?", isPresented: $isPresented, titleVisibility: .visible) {
            Button("Remove exercise and all its sets", role: .destructive, action: onRemove)
            Button("Cancel", role: .cancel) { }
        }
    }
}
