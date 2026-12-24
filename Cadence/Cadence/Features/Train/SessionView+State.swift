import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    var exerciseRemovalPresented: Binding<Bool> {
        Binding(
            get: { exerciseToRemove != nil },
            set: { isPresented in
                if !isPresented { exerciseToRemove = nil }
            })
    }

    func isBodyweight(_ exercise: Exercise) -> Bool {
        SessionViewModel.isBodyweight(exercise)
    }

    var plannedOnlyNames: [String] {
        SessionViewModel.plannedOnlyNames(session: session)
    }
    /// Resolves the planned-only movements to their catalog rows once per
    /// structural change. One catalog fetch serves every name; the previous
    /// implementation fetched the entire exercise table once per name.
    func indexedPlannedExercises() -> [String: Exercise] {
        let names = SessionViewModel.plannedOnlyNames(session: session)
        guard !names.isEmpty else { return [:] }
        let bounded = (try? WorkoutRepository.exercises(named: names, in: context)) ?? []
        var index: [String: Exercise] = [:]
        for name in names {
            let canonical = ExerciseLibrary.template(matching: name)?.name ?? name
            let ex = bounded.first(where: {
                $0.name.compare(canonical, options: .caseInsensitive) == .orderedSame
            }) ?? ExerciseCatalogSnapshot.exercise(named: name, in: context)
            if let ex {
                index[name] = ex
            } else if let ex = try? WorkoutRepository.findOrCreateExercise(named: name, in: context) {
                index[name] = ex
            }
        }
        return index
    }
    var isEmptySession: Bool {
        SessionViewModel.isEmptySession(session: session)
    }
    var plan: WorkoutPlan? {
        session.planKey.flatMap { PlanCatalog.plan(forKey: $0) }
    }
    func prescription(for name: String) -> String? {
        SessionViewModel.prescription(for: name, session: session, plan: plan, unit: settings.unit)
    }

    func isPrescribedMovement(_ name: String) -> Bool {
        SessionViewModel.isPrescribedMovement(name, session: session)
    }

    /// The live workout uses one workout-wide ladder. New sessions inherit the
    /// last completed workout's scheme (or 8-8-8), so the Rep Scheme section is
    /// usable before the user touches it.
    func seedRepSchemeIfNeeded() {
        guard isActiveSession, session.plannedRepLadder.isEmpty else { return }
        let recent = (try? WorkoutRepository.recentSessions(context, limit: 20)) ?? []
        WorkoutRepScheme.seedIfNeeded(session, from: recent)
        try? context.save()
    }

    /// Change the workout default without rewriting an exercise that has
    /// already begun. `WorkoutRepScheme` freezes started movements and updates
    /// every unstarted movement/preset row.
    func setRepScheme(_ reps: [Int]) {
        guard WorkoutRepScheme.apply(reps, to: session) else { return }
        try? context.save()
        recordActivity()
    }

    var currentRepScheme: [Int] {
        WorkoutRepScheme.effective(for: session)
    }

    func openInlineEditor(for exercise: Exercise, editingSetID: UUID? = nil,
                                  repsOverride: Int? = nil, performerID: UUID? = nil) {
        // Build the editor payload BEFORE presenting it. The sheet is driven by
        // this single item, not by separate state that may not be visible yet.
        let identity = editingSetID ?? UUID()
        let sessionSets = session.orderedSets
        let isEditing = editingSetID != nil
        let editingSet = isEditing ? sessionSets.first(where: { $0.id == editingSetID }) : nil
        if isEditing, editingSet == nil { return }
        let performerWasProvided = performerID != nil || repsOverride != nil
        let resolvedPerformerID: UUID? = isEditing
            ? (editingSet?.performedBy?.isMe ?? true ? nil : editingSet?.performedBy?.id)
            : (performerWasProvided ? performerID : nextPerson(for: exercise).flatMap { $0.isMe ? nil : $0.id })
        guard let config = editorConfig(for: exercise,
                                        editingSetID: editingSetID,
                                        identity: identity,
                                        performerID: resolvedPerformerID,
                                        repsOverride: repsOverride,
                                        sessionSets: sessionSets) else { return }

        inlineExerciseID = exercise.id
        inlineExercise = exercise
        inlineEditingSetID = editingSetID
        timers.beginWork(now: Date())
        setEditorPresentation = SetEditorPresentation(id: identity,
                                                      exercise: exercise,
                                                      editingSetID: editingSetID,
                                                      config: config)
        recordActivity(meaningful: false) // opening an editor is navigation, not a logged change
    }

    func editorConfig(for exercise: Exercise,
                      editingSetID: UUID?,
                      identity: UUID,
                      performerID: UUID?,
                      repsOverride: Int?,
                      sessionSets: [SetEntry]) -> InlineEditorConfig? {
        let isEditing = editingSetID != nil
        let editingSet = isEditing ? sessionSets.first(where: { $0.id == editingSetID }) : nil
        if isEditing, editingSet == nil { return nil }

        let defaults = performerDefaults(for: exercise, sessionSets: sessionSets)
        let own = defaults.first { $0.performerID == performerID }
        let weight: String
        let hint: Double?
        if isEditing, let set = editingSet {
            weight = Format.weightValue(set.weight, unit: settings.unit)
            hint = nil
        } else if let own, !own.weight.isEmpty {
            weight = own.weight
            hint = own.weightKg
        } else {
            // A coach load belongs to Me. A partner with no resolved load must
            // open at zero rather than silently inheriting the owner's weight.
            let prescribedKg = performerID == nil && isPrescribedMovement(exercise.name)
                ? session.prescribedLoadKg : 0
            weight = prescribedKg > 0 ? Format.weightValue(prescribedKg, unit: settings.unit) : ""
            hint = nil
        }
        let reps: Int
        if isEditing, let set = editingSet {
            reps = set.reps
        } else {
            reps = WorkoutEntryPreference.reps(in: session, performerID: performerID)
                ?? repsOverride ?? own?.reps ?? PerformerSetPlanner.defaultReps
        }
        let rpe: Int? = isEditing ? editingSet?.rpe.map { Int($0.rounded()) } : nil
        let bodyweight = isEditing ? (editingSet?.usesBodyweight ?? false) : isBodyweight(exercise)
        let nonWeighted = SessionViewModel.isNonWeighted(exercise)
        let workingSets = sessionSets.filter { $0.exercise?.id == exercise.id && !$0.isWarmup }
        let number = isEditing ? (workingSets.firstIndex(where: { $0.id == editingSet?.id }).map { $0 + 1 } ?? workingSets.count + 1) : workingSets.count + 1
        let plannedCount = session.explicitPlannedSets(forPerformerID: performerID,
                                                       exerciseName: exercise.name)?
            .filter { !$0.isWarmup && $0.kind != .warmup }.count
            ?? session.plannedRepLadder.count
        let setTotal = max(number, plannedCount)
        let editorContext = cache.state.contexts.first { $0.exerciseID == exercise.id }
            ?? cache.state.contexts.first {
                ExerciseLibrary.dedupKey($0.name) == ExerciseLibrary.dedupKey(exercise.name)
            }
        let ownerLastTime = editorContext?.performerContexts.first(where: { $0.isMe })
            .flatMap { SessionRenderModel.lastTimeSegment(
                label: $0.label, sets: $0.lastTimeSets, unit: settings.unit) }
        return InlineEditorConfig(
            id: identity,
            isEditing: isEditing,
            weight: weight,
            reps: reps,
            rpe: rpe,
            bodyweight: bodyweight,
            nonWeighted: nonWeighted,
            performerID: performerID,
            roster: rosterEntries,
            hasPartners: hasPartners,
            unit: settings.unit,
            priorWeightHint: hint,
            performerDefaults: defaults,
            weightSourceText: own?.weightSourceText,
            exerciseName: exercise.name,
            setNumberText: isEditing ? String(localized: "Editing set \(number)") : String(localized: "Set \(number) of \(setTotal)"),
            setNumber: number,
            setTotal: setTotal,
            recordedText: isEditing ? String(localized: "Recorded") : nil,
            lastTimeText: ownerLastTime,
            effortMode: lastEffortMode,
            isBarbell: exercise.resolvedLoadAccountingMode == .barbell,
            showsPlates: exercise.usesBarbellPlates,
            barWeightKg: exercise.resolvedLoadAccountingMode == .barbell
                ? (editingSet?.barWeightKg ?? exercise.effectiveDefaultBarWeightKg)
                : nil
        )
    }

    private func barOverrideKg(for exercise: Exercise, draft: SetDraft) -> Double? {
        guard exercise.resolvedLoadAccountingMode == .barbell else { return nil }
        return draft.barWeightKg
    }

    func closeInlineEditor() {
        if timers.mode == .work {
            timers.beginRest(now: Date())
        }
        inlineExerciseID = nil
        inlineExercise = nil
        inlineEditingSetID = nil
        setEditorPresentation = nil
    }
    func recordInlineSet(for exercise: Exercise, editingSetID: UUID?, draft: SetDraft) {
        if draft.repsWereEdited {
            WorkoutEntryPreference.setReps(draft.reps, in: session, performerID: draft.performerID)
        }
        let enteredKg = SessionViewModel.canonicalKg(input: draft.weightString, unit: draft.unit,
                                                     plateRounding: settings.plateRounding)
        let normalized = SessionViewModel.normalizedSetEntry(
            exercise: exercise, requestedWeightKg: enteredKg,
            requestedUsesBodyweight: draft.bodyweight)
        let kg = normalized.weightKg
        let rpe = draft.rpe.map(Double.init)
        if let editingSetID,
           let editing = session.orderedSets.first(where: { $0.id == editingSetID }) {
            let before: [MuscleGroup: Double] = editing.isWarmup || !editing.isOwnerSet
                ? [:] : (editing.exercise?.volumeCredits ?? [:])
            try? WorkoutRepository.updateSet(editing, weightKg: kg, reps: draft.reps,
                                             rpe: .some(rpe),
                                             usesBodyweight: normalized.usesBodyweight,
                                             performedBy: .some(people(for: draft.performerID)),
                                             barWeightKg: barOverrideKg(for: exercise, draft: draft),
                                             in: context)
            let after: [MuscleGroup: Double] = draft.performerID == nil ? exercise.volumeCredits : [:]
            postVolumeChange(date: editing.completedAt,
                             delta: after.merging(before.mapValues { -$0 }) { $0 + $1 })
            refreshLiveVolume()
        } else {
            addSet(to: exercise, weightKg: kg, reps: draft.reps, rpe: rpe, isWarmup: false,
                   usesBodyweight: draft.bodyweight, note: nil, performedBy: people(for: draft.performerID),
                   barWeightKg: draft.barWeightKg)
        }
        focusActivePending = true
        pendingScrollExerciseID = exercise.id
        timers.beginRest(now: Date())
        closeInlineEditor()
    }

    /// The current planned row is intentionally loggable without opening the
    /// editor. It still goes through the same repository/save path as the
    /// editor, so PRs, volume credits, rest and haptics stay consistent.
    func logPendingSet(_ pending: SessionRenderModel.PendingSetDisplay, for exercise: Exercise) {
        // One shared path for the row check, the dock, and the Live Activity.
        logPendingSetV2(pending, for: exercise)
    }
    func deleteInlineSet(editingSetID: UUID?) {
        guard let setID = editingSetID,
              let set = session.orderedSets.first(where: { $0.id == setID }) else { return }
        let delta: [MuscleGroup: Double] = set.isWarmup || !set.isOwnerSet
            ? [:] : (set.exercise?.volumeCredits ?? [:]).mapValues { -$0 }
        let completedAt = set.completedAt
        try? WorkoutRepository.deleteSet(set, keepExercisePlanned: true, in: context)
        postVolumeChange(date: completedAt, delta: delta)
        refreshLiveVolume()
        closeInlineEditor()
    }
    func people(for id: UUID?) -> Person? {
        guard let id else { return nil }
        return allPeople.first { $0.id == id }
    }
    func exerciseForID(_ id: UUID) -> Exercise? {
        session.exercisesInOrder.first { $0.id == id }
            ?? plannedExerciseIndex.values.first { $0.id == id }
    }
    func setPerformedBy(_ set: SetEntry, performerID: UUID?) -> Bool {
        SessionViewModel.setPerformedBy(set, performerID: performerID)
    }
    func setPerformedBy(_ set: SetEntry, person: Person) -> Bool {
        person.isMe ? set.isOwnerSet : (set.performedBy?.id == person.id)
    }
}
