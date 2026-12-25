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
        VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
            sessionStatusGroup
            sessionHeaderBanners
            sessionEmptyActions
            sessionExerciseList
            addExerciseSection
            if !isActiveSession && isManualLog {
                CadenceActionButton(title: String(localized: "Done"), systemImage: "checkmark") {
                    finishManualLog()
                }
                .accessibilityIdentifier("log.done")
            }
        }
        .padding(.top, CadenceTheme.pageTopInset)
        .padding(.bottom, CadenceTheme.pageBottomInset)
        .accessibilityRotor("Exercises", entries: cache.state.contexts, entryID: \.exerciseID, entryLabel: \.name)
        .accessibilityRotor("Unlogged sets", entries: pendingRotorEntries, entryID: \.id, entryLabel: \.label)
        .sensoryFeedback(.success, trigger: setLoggedRevision)
        .animation(reduceMotion ? nil : CadenceMotion.emphasis, value: setLoggedRevision)
    }

    @ViewBuilder
    var sessionBottomBar: some View {
        if usesStrengthFocusFlow {
            strengthFocusBottomBar
        } else if isActiveSession {
            CadenceBottomBar {
                VStack(alignment: .leading, spacing: 8) {
                    if rest.isRunning {
                        RestTimerBar(model: rest,
                                     nextUpText: restNextUpText,
                                     onComplete: {
                                         timers.beginWork(now: Date())
                                         Haptics.restComplete()
                                         UIAccessibility.post(notification: .announcement,
                                                              argument: String(localized: "Rest complete. Ready for the next set."))
                                     },
                                     onChange: { syncRestEnd(to: $0) })
                    }
                    if let dock = nextUpDockPresentation {
                        NextUpDock(presentation: dock.presentation, tint: dock.tint,
                                   onLog: logNextUp, onOpen: openNextUpEditor)
                    } else if cache.state.contexts.isEmpty {
                        CadenceActionButton(title: String(localized: "Add exercise"),
                                            systemImage: "plus",
                                            emphasis: .secondary) {
                            pickerPresented = true
                        }
                        .accessibilityIdentifier("session.addExercise")
                    } else {
                        CadenceActionButton(title: String(localized: "Finish"),
                                            systemImage: "checkmark") {
                            showFinishConfirm = true
                        }
                        .accessibilityIdentifier("workout.end")
                    }
                }
            }
        }
    }

    private var sessionSurfaceBase: some View {
        sessionAdaptiveBody
        .safeAreaInset(edge: .bottom, spacing: 0) {
            sessionBottomBar
        }
        .navigationTitle(Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .toolbar(usesStrengthFocusFlow ? Visibility.hidden : Visibility.visible, for: .navigationBar)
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
                        CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { volumeSummaryPresented = false }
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
                            CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { detailExercise = nil }
                        }
                    }
            }
        }
        .sheet(item: $restNextExerciseDetail) { exercise in
            NavigationStack {
                ExerciseDetailView(
                    exercise: exercise,
                    actionTitle: String(localized: "Swap"),
                    actionSystemImage: "arrow.triangle.2.circlepath",
                    onAddToWorkout: {
                        restNextExerciseDetail = nil
                        let target: ExerciseSwap.SwapTarget = session.exercisesInOrder.contains {
                            $0.id == exercise.id
                        } ? .logged(exerciseID: exercise.id) : .planned(name: exercise.name)
                        refreshStrengthSheetsAfterTransition { swapTarget = target }
                    })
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
                                hasContexts: !cache.state.contexts.isEmpty) { action in
                pendingWorkoutMenuAction = action
                workoutMenuPresented = false
            }
        }
        .fullScreenCover(item: $setEditorPresentation, onDismiss: closeInlineEditor) { presentation in
            setEditorSheet(presentation)
        }
        .fullScreenCover(isPresented: $coolingDown, content: cooldownOverlay)
        .task { _ = try? WorkoutRepository.me(in: context) }
        .task { applyScreenshotSessionRoute() }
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
        // Isolated leaf ticker: the 5-second timer never invalidates this
        // view's large body; only the callback runs.
        .background(SessionIdleTicker { handleIdleTimer(Date()) })
        .modifier(SessionFinishConfirmationModifier(
            isPresented: $showFinishConfirm,
            onFinish: { endWorkout() },
            onCoolDown: startCooldownAfterDialog))
        .sheet(isPresented: $showWorkoutCompletePrompt,
               onDismiss: handleWorkoutCompleteSheetDismissed) {
            workoutCompleteSheetView
        }
        .modifier(SessionDeleteConfirmationModifier(isPresented: $showDeleteConfirm,
                                                     onDelete: deleteSessionFromConfirmation))
        .sheet(isPresented: $datePickerPresented, content: sessionDatePickerSheet)
        .sheet(isPresented: $endDatePickerPresented, content: sessionEndDatePickerSheet)
        .confirmationDialog("Heart Rate", isPresented: $showHRInfo, titleVisibility: .visible) {
            Button("Connect") { model.startWatchStrength() }
                .accessibilityIdentifier("session.watch.reconnect")
            Button("Done", role: .cancel) {}
        } message: {
            Text(model.watchHRKnownStatus())
        }
        .sheet(isPresented: $showHRConnect) {
            HRConnectView(workoutType: nil, showsIntensityEstimate: true,
                          startsStrengthWatch: true) { _, _ in
                showHRConnect = false
            }
        }
        .modifier(ExerciseRemovalConfirmationModifier(isPresented: exerciseRemovalPresented,
                                                       onRemove: removeExerciseFromConfirmation))
    }

    var body: some View {
        sessionPresentation
    }
}
