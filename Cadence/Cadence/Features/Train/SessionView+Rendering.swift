import SwiftUI
import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
extension SessionView {
    @ViewBuilder
    var scrollContent: some View {
        VStack(alignment: .leading, spacing: CGFloat(LayoutMetrics.sectionSpacing)) {
            if isManualLog { loggedDateBanner }
            if active.strengthSession?.id != session.id && !isManualLog {
                editableMetadataRow
            }
            if hasPartners { partnerRosterStrip }
            if let plan { planBanner(plan) }
            // Planning belongs before the first set. Once logging starts, the
            // same presets live in the workout options sheet.
            if (isActiveSession || isManualLog) && session.orderedSets.isEmpty {
                SessionRepSchemeSection(scheme: currentRepScheme, onChange: setRepScheme)
            }
            if isEmptySession {
                CadenceActionButton(title: String(localized: "Use a Workout Routine"),
                                    systemImage: "list.bullet.rectangle.portrait") {
                    routinePickerPresented = true
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("session.useRoutine")

                CadenceActionButton(title: String(localized: "Use Previous Workout"),
                                    systemImage: "clock.arrow.circlepath",
                                    emphasis: .secondary) {
                    usePreviousPresented = true
                }
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("session.usePrevious")

                ContentUnavailableView("Empty workout",
                                       systemImage: "dumbbell",
                                       description: Text("Use a routine, a previous workout, or add exercises below."))
            }
            // Exercise rows are one continuous list: tight spacing between
            // them, with the page rhythm reserved for sections around it.
            VStack(alignment: .leading, spacing: 8) {
                ForEach(cache.state.contexts, id: \.exerciseID) { ctx in
                    exerciseCardView(for: ctx)
                        .id(ctx.exerciseID)
                }
                ForEach(plannedOnlyNames.filter { name in
                    !cache.state.contexts.contains {
                        $0.name.caseInsensitiveCompare(name) == .orderedSame
                    }
                }, id: \.self) { name in
                    plannedCard(name)
                }
            }
            addExerciseSection
            if !isActiveSession && isManualLog {
                CadenceActionButton(title: String(localized: "Done"), systemImage: "checkmark") {
                    finishManualLog()
                }
                .accessibilityIdentifier("log.done")
            }
        }
        .padding(CGFloat(LayoutMetrics.pagePadding))
        .accessibilityRotor("Exercises", entries: cache.state.contexts, entryID: \.exerciseID, entryLabel: \.name)
        .accessibilityRotor("Unlogged sets", entries: pendingRotorEntries, entryID: \.id, entryLabel: \.label)
        .sensoryFeedback(.success, trigger: setLoggedRevision)
        .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: setLoggedRevision)
    }

    private var sessionSurfaceBase: some View {
        sessionScrollSurface
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isActiveSession {
                VStack(spacing: 8) {
                    if rest.isRunning {
                        RestTimerBar(model: rest,
                                     nextUpText: restNextUpText,
                                     onComplete: {
                                         timers.beginWork(now: Date())
                                         Haptics.restComplete()
                                         UIAccessibility.post(notification: .announcement,
                                                              argument: String(localized: "Rest complete. Ready for the next set."))
                                     },
                                     onChange: { syncRestAlarm(to: $0) })
                    } else if let dock = nextUpDockPresentation {
                        NextUpDock(presentation: dock.presentation, tint: dock.tint,
                                   onLog: logNextUp, onOpen: openNextUpEditor)
                    }
                    WorkoutControlBar(
                        isPaused: active.isPaused,
                        onPauseToggle: togglePause,
                        onEnd: endWorkout,
                        // "Cool down, then finish" starts the cooldown immediately;
                        // a second confirmation dialog here was redundant.
                        onCoolDown: startCooldownAfterDialog,
                        endTitle: String(localized: "Finish"),
                        confirmTitle: String(localized: "Finish workout?"),
                        confirmMessage: String(localized: "This finishes and saves your workout.")
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 8)
            }
        }
        .navigationTitle("Workout")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) {
            if isActiveSession {
                WorkoutElapsedHeader(clock: active.clock, isPaused: active.isPaused, timers: $timers,
                                     trailing: AnyView(SessionLiveHRInline()))
            }
        }
        .toolbar { toolbarContent }
        .overlay { sessionTopOverlay }
        .overlay(alignment: .bottom) {
            if isActiveSession && !settings.hasSeenFirstSetCoachMark &&
               !ScreenshotSupport.hidesFirstSetCoachMark &&
               session.orderedSets.isEmpty && !cache.state.contexts.isEmpty {
                FirstSetCoachMark {
                    settings.hasSeenFirstSetCoachMark = true
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(3)
            }
        }
        .overlay(alignment: .bottom) {
            if let undo = quickLogUndo {
                UndoToast(undo: undo,
                          onUndo: { undoQuickLog(undo) },
                          onDismiss: {
                              if quickLogUndo?.id == undo.id { quickLogUndo = nil }
                          })
                    .padding(.horizontal, 16)
                    .padding(.bottom, 104)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(4)
            }
        }
        .keepAwake(!isManualLog)
    }

    private var sessionPresentation: some View {
        sessionSurfaceBase
        .task(id: refreshSignature, refreshSession)
        .onAppear(perform: handleSessionAppear)
        .onDisappear(perform: handleSessionDisappear)
        .sheet(isPresented: $pickerPresented) {
            ExercisePickerView(action: .add,
                               autoFocusSearch: true,
                               directPick: true,
                               onPick: handleExercisePickerSelection)
        }
        .sheet(item: $suggestExerciseRequest, content: suggestedExerciseSheet)
        .sheet(isPresented: $volumeSummaryPresented) {
            NavigationStack {
                ScrollView {
                    LiveWorkoutVolumeSummary(state: liveVolumeState,
                                             expanded: .constant(true),
                                             performers: liveVolumePerformers,
                                             performerStates: liveVolumePerformerStates)
                        .padding(CGFloat(LayoutMetrics.pagePadding))
                }
                .navigationTitle("Volume Summary")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { volumeSummaryPresented = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $detailExercise) { exercise in
            NavigationStack {
                ExerciseDetailView(exercise: exercise)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { detailExercise = nil }
                        }
                    }
            }
        }
        .sheet(item: $swapTarget) { target in
            let pickAction: ExercisePickerView.PickAction = {
                switch target {
                // A logged exercise has a known source, so restore the similarity
                // ranked swap surface instead of falling through to plain search.
                case .logged: return .swap
                case .planned: return .swap
                }
            }()
            ExercisePickerView(action: pickAction, source: {
                switch target {
                case .logged(let exerciseID): return exerciseForID(exerciseID)
                case .planned(let oldName): return plannedExerciseIndex[oldName]
                }
            }()) { picked in
                switch target {
                case .planned(let oldName):
                    swapPlannedExercise(oldName: oldName, newName: picked.name)
                case .logged(let exerciseID):
                    if let old = exerciseForID(exerciseID), old.id != picked.id {
                        _ = try? WorkoutRepository.changeExercise(in: session, from: old, to: picked, in: context)
                        recordActivity()
                    }
                }
            }
        }
        .sheet(isPresented: $managePartnersPresented) { managePartnersSheet }
        .sheet(isPresented: $addPartnerPresented) { addPartnerSheet }
        .onChange(of: addPartnerPresented) { _, presented in
            guard !presented else { return }
            let exercise = inlineExercise ?? returningSetEditorExercise
            let setID = inlineExercise != nil ? inlineEditingSetID : returningSetEditorSetID
            returningSetEditorExercise = nil
            returningSetEditorSetID = nil
            guard let exercise else { return }
            openInlineEditor(for: exercise, editingSetID: setID)
        }
        .sheet(isPresented: $routinePickerPresented) {
            WorkoutRoutinePicker { plan in
                _ = try? WorkoutRepository.apply(plan, to: session, in: context)
                recordActivity()
            }
        }
        .sheet(isPresented: $usePreviousPresented) {
            PreviousWorkoutPicker(excluding: session) { past in
                _ = try? WorkoutRepository.copyExercisePlan(from: past, into: session, in: context)
                recordActivity()
            }
        }
        .sheet(isPresented: $showWeightInfo) { weightInfoSheet }
        .sheet(isPresented: $showDumbbellInfo) { dumbbellInfoSheet }
        .sheet(isPresented: $showKettlebellInfo) { kettlebellInfoSheet }
        .sheet(isPresented: $equipmentRestrictionsPresented, onDismiss: {
            equipmentRestrictionToast = true
        }) {
            NavigationStack {
                EquipmentRestrictionsView(onDone: {
                    equipmentRestrictionsPresented = false
                    equipmentRestrictionToast = true
                })
            }
        }
        .equipmentRestrictionToast(isPresented: $equipmentRestrictionToast)
        .sheet(isPresented: $workoutSettingsPresented, onDismiss: {
            settings.lastStrengthSettings = workoutSettings
        }) {
            WorkoutSettingsSheet(
                warmupMinutes: $workoutSettings.warmupMinutes,
                cooldownMinutes: $workoutSettings.cooldownMinutes,
                restSeconds: $workoutSettings.restSeconds,
                autoStartRest: $workoutSettings.autoStartRest,
                preWorkoutCountdown: $workoutSettings.preWorkoutCountdown,
                autoEndOnIdle: $workoutSettings.autoEndOnIdle,
                idleTimeoutMinutes: $workoutSettings.idleTimeoutMinutes,
                plateRounding: $workoutSettings.plateRounding)
        }
        .modifier(SuggestionFailureAlertModifier(isPresented: $suggestExerciseFailed))
        .sheet(isPresented: $workoutMenuPresented, onDismiss: performWorkoutMenuAction) {
            WorkoutOptionsSheet(plan: plan,
                                isActive: active.strengthSession?.id == session.id,
                                healthSaved: healthSaved,
                                hasSets: session.hasSets,
                                hasContexts: !cache.state.contexts.isEmpty,
                                repScheme: currentRepScheme,
                                onRepSchemeChange: setRepScheme) { action in
                pendingWorkoutMenuAction = action
                workoutMenuPresented = false
            }
        }
        .sheet(item: $setEditorPresentation, onDismiss: closeInlineEditor) { presentation in
            setEditorSheet(presentation)
        }
        .fullScreenCover(isPresented: $coolingDown, content: cooldownOverlay)
        .task { _ = try? WorkoutRepository.me(in: context) }
        .onAppear(perform: startWatchIfNeeded)
        .onAppear { timers.startRestIfNeeded(now: Date()) }
        .onChange(of: rest.isRunning) { _, running in
            // The visible rest minibar and the top-level Work/Rest interval are
            // one timeline: starting Rest switches the header to Rest, and rest
            // completion (or Skip) automatically returns it to Work.
            if running {
                timers.beginRest(now: Date())
            } else if timers.mode == .rest {
                timers.beginWork(now: Date())
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .cadenceLiveActivityActionRequested), perform: handleLiveActivityRequest)
        .onDisappear(perform: handleSessionDisappear)
        // Keep the Date publisher closure explicit. Passing the method as a
        // `perform:` witness makes Swift 6.3 emit an oversized reabstraction
        // thunk for this view's generic modifier chain.
        .onReceive(idleTimer) { date in
            handleIdleTimer(date)
        }
        .confirmationDialog("Workout complete", isPresented: $showWorkoutCompletePrompt,
                            titleVisibility: .visible) {
            Button("Add exercise") { addExerciseAfterCompletionPrompt() }
                .accessibilityIdentifier("workout.complete.addExercise")
            Button("Finish workout") { endWorkout() }
                .accessibilityIdentifier("workout.complete.finish")
            Button("Keep going", role: .cancel) {}
                .accessibilityIdentifier("workout.complete.cancel")
        } message: {
            Text("Add another exercise or finish and save your workout.")
        }
        .modifier(SessionDeleteConfirmationModifier(isPresented: $showDeleteConfirm,
                                                     onDelete: deleteSessionFromConfirmation))
        .sheet(isPresented: $datePickerPresented, content: sessionDatePickerSheet)
        .sheet(isPresented: $endDatePickerPresented, content: sessionEndDatePickerSheet)
        .confirmationDialog("Heart Rate", isPresented: $showHRInfo, titleVisibility: .visible) {
            Button("Reconnect Apple Watch HR") { model.reconnectWatchHR() }
                .accessibilityIdentifier("session.watch.reconnect")
            Button("Done", role: .cancel) {}
        } message: {
            Text(model.watchHRStatusText)
        }
        .modifier(ExerciseRemovalConfirmationModifier(isPresented: exerciseRemovalPresented,
                                                       onRemove: removeExerciseFromConfirmation))
    }

    var body: some View {
        sessionPresentation
    }
}
