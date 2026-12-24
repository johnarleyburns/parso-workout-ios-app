import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    func strengthFocusSheets<Content: View>(_ content: Content) -> some View {
        content
            .sheet(isPresented: $strengthKeypadPresented) { strengthKeypadSheetView }
            .sheet(isPresented: $strengthLastTimePresented) { strengthLastTimeSheetView }
            .sheet(isPresented: $strengthPlatesPresented) { strengthPlatesSheetView }
            .sheet(isPresented: $strengthHowToPresented, onDismiss: { markStrengthHowToSeen() }) {
                strengthHowToSheetView
            }
            .sheet(isPresented: $strengthPlanPresented) { strengthPlanSheetView }
            .sheet(isPresented: strengthSetsSheetBinding) { strengthSetsSheetView }
            .sheet(item: $strengthRemoveTarget) { exercise in
                StrengthRemoveConfirmationSheet(
                    exerciseName: exercise.name.localizedExerciseName,
                    onRemove: { confirmStrengthRemove(exercise) },
                    onCancel: { strengthRemoveTarget = nil })
            }
            .sheet(isPresented: $strengthAddPresented) { strengthAddSheetView }
            .sheet(isPresented: $strengthOptionsPresented) { strengthOptionsSheetView }
            .sheet(isPresented: $strengthRepSchemePresented) {
                RepSchemeSheet(current: currentRepScheme) { reps in
                    setRepScheme(reps)
                }
            }
            .sheet(isPresented: $strengthFinishPresented) { strengthFinishSheetView }
            .sheet(isPresented: $strengthWorkoutDetailsPresented) { strengthWorkoutDetailsSheetView }
            .sheet(isPresented: $liveRoutineDetailsPresented) { liveRoutineDetailsSheetView }
    }

    var strengthSetsSheetBinding: Binding<Bool> {
        Binding(
            get: { strengthSetsExerciseID != nil },
            set: { presented in
                if !presented { strengthSetsExerciseID = nil }
            })
    }

    @ViewBuilder
    var strengthKeypadSheetView: some View {
        if let draft = strengthFocusDraft, let exercise = strengthFocusExercise() {
            StrengthKeypadSheet(
                exerciseName: exercise.name.localizedExerciseName,
                setNumber: draft.setNumber,
                unit: draft.unit,
                initialMode: strengthKeypadMode,
                initialWeightText: draft.totalWeightDisplayText,
                initialReps: draft.reps,
                onApplyWeight: { applyStrengthWeight($0) },
                onApplyReps: { applyStrengthReps($0) })
        }
    }

    @ViewBuilder
    var strengthLastTimeSheetView: some View {
        if let draft = strengthFocusDraft, let exercise = strengthFocusExercise() {
            StrengthLastTimeSheet(
                exerciseName: exercise.name.localizedExerciseName,
                sets: strengthLastTimeSets(for: draft),
                unit: draft.unit,
                onUse: { applyStrengthLastTime($0) })
        }
    }

    @ViewBuilder
    var strengthPlatesSheetView: some View {
        if let draft = strengthFocusDraft, let exercise = strengthFocusExercise() {
            StrengthPlatesSheet(
                exerciseName: exercise.name.localizedExerciseName,
                unit: draft.unit,
                targetDisplayWeight: draft.weight,
                barWeightKg: draft.barWeightKg ?? exercise.effectiveDefaultBarWeightKg,
                profileID: "barbell",
                onApplyPlateMath: { plates, barKg in
                    applyStrengthPlateMath(plates: plates, barWeightKg: barKg)
                })
        }
    }

    @ViewBuilder
    var strengthHowToSheetView: some View {
        if let exercise = strengthHowToExercise() {
            StrengthHowToSheet(exercise: exercise) {
                strengthHowToPresented = false
            }
        }
    }

    @ViewBuilder
    var strengthPlanSheetView: some View {
        StrengthPlanSheet(
            sessionTitle: session.title.isEmpty ? String(localized: "Workout") : session.title,
            elapsedSubtitle: strengthPlanElapsedSubtitle,
            rows: strengthPlanRows(),
            exercisesByID: strengthPlanExercisesByID(),
            hasWorkoutDetails: plan != nil,
            isEditing: $strengthPlanEditing,
            onSelect: { openStrengthSetsFromPlan($0) },
            onMove: { id, offset in moveStrengthExercise(id: id, by: offset) },
            onRemoveRequest: { id in
                strengthPlanPresented = false
                refreshStrengthSheetsAfterTransition { requestStrengthRemove(exerciseID: id) }
            },
            onAddExercise: { presentStrengthAdd() },
            onFinish: {
                strengthPlanPresented = false
                refreshStrengthSheetsAfterTransition { strengthFinishPresented = true }
            },
            onClose: {
                strengthPlanEditing = false
                strengthPlanPresented = false
            },
            onVolumeSummary: {
                strengthPlanPresented = false
                refreshStrengthSheetsAfterTransition { volumeSummaryPresented = true }
            },
            onWorkoutDetails: {
                strengthPlanPresented = false
                refreshStrengthSheetsAfterTransition { strengthWorkoutDetailsPresented = true }
            })
    }

    @ViewBuilder
    var strengthSetsSheetView: some View {
        if let id = strengthSetsExerciseID, let exercise = exerciseForID(id) {
            let context = cache.state.contexts.first { $0.exerciseID == id }
            StrengthSetsSheet(
                exercise: exercise,
                context: context,
                unit: settings.unit,
                repScheme: currentRepScheme,
                onRepSchemeChange: { setRepScheme($0) },
                onTapSet: { setID in editStrengthSet(exerciseID: id, setID: setID) },
                onAddSet: { startStrengthAddSet(exerciseID: id) },
                onSwap: {
                    let target: ExerciseSwap.SwapTarget = session.exercisesInOrder.contains {
                        $0.id == id
                    } ? .logged(exerciseID: id) : .planned(name: exercise.name)
                    strengthSetsExerciseID = nil
                    strengthPlanPresented = false
                    refreshStrengthSheetsAfterTransition { swapTarget = target }
                },
                onRemove: {
                    strengthSetsExerciseID = nil
                    refreshStrengthSheetsAfterTransition { requestStrengthRemove(exerciseID: id) }
                },
                onBack: { backToStrengthPlanFromSets() },
                onContinue: { continueFromStrengthSets(id) })
        }
    }

    @ViewBuilder
    var strengthAddSheetView: some View {
        StrengthAddExerciseSheet(
            request: strengthAddRequest,
            recentNames: recentExerciseNames,
            exerciseForName: { name in
                exerciseForName(named: name) ?? plannedExerciseIndex[name]
            },
            onAddSuggested: { suggestion in
                addSuggestedExercise(suggestion)
                strengthAddPresented = false
                handleStrengthAdded(name: suggestion.name)
            },
            onAddExercise: { exercise in
                handleExercisePickerSelection(exercise)
                strengthAddPresented = false
                handleStrengthAdded(name: exercise.name, exercise: exercise)
            },
            onClose: { strengthAddPresented = false })
    }

    /// Accepting an exercise always lands on its set entry, wherever Add
    /// exercise was opened from (plan, options, rest or a finished workout).
    func handleStrengthAdded(name: String, exercise: Exercise? = nil) {
        let added = exercise ?? exerciseForName(named: name)
            ?? (try? WorkoutRepository.findOrCreateExercise(named: name, in: context))
        if strengthRestVisible {
            rest.skip()
            syncRestEnd(to: nil)
            timers.beginWork(now: Date())
            strengthRestVisible = false
            strengthSetFlow.advanceToNextSet()
        }
        // The index refreshes in the background; set entry must not fall back
        // to another planned exercise until then.
        if let added { plannedExerciseIndex[added.name] = added }
        strengthFocusExerciseID = added?.id
        strengthFocusEditingSetID = nil
        strengthExtraSetExerciseID = nil
        strengthFocusDraft = nil
        refreshStrengthFocusDraftSoon()
    }

    func presentStrengthAdd() {
        strengthAddRequestTask?.cancel()
        strengthAddRequest = nil
        let needsTransition = strengthPlanPresented || strengthOptionsPresented
        strengthPlanPresented = false
        strengthOptionsPresented = false
        // Present immediately; Best Fit updates when the background request
        // finishes. Search and Recent are usable from the first frame.
        if needsTransition {
            refreshStrengthSheetsAfterTransition { strengthAddPresented = true }
        } else {
            strengthAddPresented = true
        }
        strengthAddRequestTask = Task { @MainActor in
            guard let request = await makeSuggestedExerciseRequestAsync() else {
                guard !Task.isCancelled else { return }
                strengthAddPresented = false
                suggestExerciseFailed = true
                return
            }
            guard !Task.isCancelled else { return }
            strengthAddRequest = request
        }
    }

    @ViewBuilder
    var strengthOptionsSheetView: some View {
        let exerciseName = strengthOptionsExercise?.name.localizedExerciseName ?? ""
        StrengthOptionsSheet(
            exerciseName: exerciseName,
            currentKind: strengthFocusCurrentKind,
            restSeconds: settings.restSeconds,
            healthSaved: healthSaved,
            hasSets: session.hasSets,
            isPaused: active.isPaused,
            showsEffort: settings.showStrengthEffort,
            heartRateValue: strengthHeartRateValue,
            repScheme: currentRepScheme,
            onSelect: { performStrengthOption($0) })
    }

    var strengthHeartRateValue: String {
        switch model.hrm.source {
        case .appleWatch: return String(localized: "Watch")
        case .bluetooth: return String(localized: "Strap")
        default: return "—"
        }
    }

    func performStrengthOption(_ action: StrengthOptionsAction) {
        switch action {
        case .swapExercise:
            let exercise = strengthOptionsExercise
            strengthOptionsPresented = false
            guard let exercise else { return }
            let target: ExerciseSwap.SwapTarget = session.exercisesInOrder.contains {
                $0.id == exercise.id
            } ? .logged(exerciseID: exercise.id) : .planned(name: exercise.name)
            refreshStrengthSheetsAfterTransition { swapTarget = target }
        case .addSet:
            strengthOptionsPresented = false
            if let id = strengthOptionsExercise?.id { startStrengthAddSet(exerciseID: id) }
        case .removeExercise:
            let id = strengthOptionsExercise?.id
            strengthOptionsPresented = false
            guard let id else { return }
            refreshStrengthSheetsAfterTransition { requestStrengthRemove(exerciseID: id) }
        case .addExercise:
            presentStrengthAdd()
        case .restTimer, .workoutSettings:
            strengthOptionsPresented = false
            workoutSettings = settings.lastStrengthSettings
            refreshStrengthSheetsAfterTransition { workoutSettingsPresented = true }
        case .setType(let kind):
            strengthOptionsPresented = false
            applyStrengthSetKind(kind)
        case .minimizeWorkout:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { active.minimize() }
        case .partners:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { managePartnersPresented = true }
        case .heartRate:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { showHRConnect = true }
        case .restrictEquipment:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { equipmentRestrictionsPresented = true }
        case .startCoolDown:
            strengthOptionsPresented = false
            startCooldownAfterDialog()
        case .finishWorkout:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { strengthFinishPresented = true }
        case .saveHealth:
            strengthOptionsPresented = false
            Task { await saveToHealth() }
        case .pause:
            strengthOptionsPresented = false
            togglePause()
        case .toggleShowEffort:
            settings.showStrengthEffort.toggle()
            Haptics.selection()
        case .routineDetails:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { liveRoutineDetailsPresented = true }
        case .repScheme:
            strengthOptionsPresented = false
            refreshStrengthSheetsAfterTransition { strengthRepSchemePresented = true }
        }
    }

    func applyStrengthSetKind(_ kind: SetKind) {
        if let editingID = strengthFocusEditingSetID,
           let entry = session.orderedSets.first(where: { $0.id == editingID }) {
            try? WorkoutRepository.updateSet(entry, isWarmup: kind == .warmup, kind: kind,
                                             in: context)
            refreshLiveVolume()
            recordActivity()
            setLoggedRevision &+= 1
        } else {
            strengthNextSetKind = kind
        }
    }

    @ViewBuilder
    var strengthFinishSheetView: some View {
        StrengthFinishSheet(
            onCoolDown: {
                strengthFinishPresented = false
                startCooldownAfterDialog()
            },
            onFinish: {
                strengthFinishPresented = false
                refreshStrengthSheetsAfterTransition { endWorkout() }
            },
            onDelete: {
                strengthFinishPresented = false
                refreshStrengthSheetsAfterTransition { showDeleteConfirm = true }
            },
            onCancel: { strengthFinishPresented = false })
    }

    @ViewBuilder
    var strengthWorkoutDetailsSheetView: some View {
        if let plan {
            NavigationStack {
                RoutineDetailView(plan: plan)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") {
                                strengthWorkoutDetailsPresented = false
                            }
                        }
                    }
            }
        }
    }
}
