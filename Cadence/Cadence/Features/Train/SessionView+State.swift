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
    /// structural change instead of once per redraw.
    func indexedPlannedExercises() -> [String: Exercise] {
        let names = SessionViewModel.plannedOnlyNames(session: session)
        guard !names.isEmpty else { return [:] }
        var index: [String: Exercise] = [:]
        for name in names {
            if let ex = try? WorkoutRepository.findOrCreateExercise(named: name, in: context) {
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

    func openInlineEditor(for exercise: Exercise, editingSetID: UUID? = nil,
                                  repsOverride: Int? = nil, performerID: UUID? = nil) {
        inlineExerciseID = exercise.id
        inlineExercise = exercise
        inlineEditingSetID = editingSetID
        setEditorIdentity = editingSetID ?? UUID()
        pendingRepsOverride = repsOverride
        pendingPerformerID = performerID
        pendingPerformerWasProvided = performerID != nil || repsOverride != nil
        timers.beginWork(now: Date())
        setEditorRoute = editingSetID.map { .edit(exerciseID: exercise.id, setID: $0) } ?? .add(exerciseID: exercise.id)
        if !dumbbellInfoShown, case .dumbbell = exercise.equipmentValue {
            dumbbellInfoShown = true
            showDumbbellInfo = true
        }
        if !kettlebellInfoShown, case .kettlebell = exercise.equipmentValue {
            kettlebellInfoShown = true
            showKettlebellInfo = true
        }
        recordActivity(meaningful: false) // opening an editor is navigation, not a logged change
    }
    func inlineEditorConfig() -> InlineEditorConfig? {
        guard inlineExerciseID != nil, let exercise = inlineExercise else { return nil }
        let isEditing = inlineEditingSetID != nil
        let editingSet = isEditing ? session.orderedSets.first(where: { $0.id == inlineEditingSetID }) : nil
        if isEditing, editingSet == nil { return nil }
        let performerID: UUID? = isEditing
            ? (editingSet?.performedBy?.isMe ?? true ? nil : editingSet?.performedBy?.id)
            : (pendingPerformerWasProvided
                ? pendingPerformerID
                : nextPerson(for: exercise).flatMap { $0.isMe ? nil : $0.id })

        let defaults = performerDefaults(for: exercise)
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
                ?? pendingRepsOverride ?? own?.reps ?? PerformerSetPlanner.defaultReps
        }
        let rpe: Int? = isEditing ? editingSet?.rpe.map { Int($0.rounded()) } : nil
        let bodyweight = isEditing ? (editingSet?.usesBodyweight ?? false) : isBodyweight(exercise)
        let nonWeighted = SessionViewModel.isNonWeighted(exercise)
        let workingSets = session.orderedSets.filter { $0.exercise?.id == exercise.id && !$0.isWarmup }
        let number = isEditing ? (workingSets.firstIndex(where: { $0.id == editingSet?.id }).map { $0 + 1 } ?? workingSets.count + 1) : workingSets.count + 1
        let setTotal = max(number, session.plannedRepLadder.count)
        let editorContext = cache.state.contexts.first { $0.exerciseID == exercise.id }
            ?? cache.state.contexts.first {
                ExerciseLibrary.dedupKey($0.name) == ExerciseLibrary.dedupKey(exercise.name)
            }
        let ownerLastTime = editorContext?.performerContexts.first(where: { $0.isMe })
            .flatMap { SessionRenderModel.lastTimeSegment(
                label: $0.label, sets: $0.lastTimeSets, unit: settings.unit) }
        return InlineEditorConfig(
            id: isEditing ? (editingSet?.id ?? setEditorIdentity) : setEditorIdentity,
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
            effortMode: lastEffortMode
        )
    }
    func closeInlineEditor() {
        if timers.mode == .work {
            timers.beginRest(now: Date())
        }
        inlineExerciseID = nil
        inlineExercise = nil
        inlineEditingSetID = nil
        pendingRepsOverride = nil
        pendingPerformerID = nil
        pendingPerformerWasProvided = false
        setEditorRoute = nil
    }
    func recordInlineSet(for exercise: Exercise, draft: SetDraft) {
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
        if let editingSetID = inlineEditingSetID,
           let editing = session.orderedSets.first(where: { $0.id == editingSetID }) {
            let before: [MuscleGroup: Double] = editing.isWarmup || !editing.isOwnerSet
                ? [:] : (editing.exercise?.volumeCredits ?? [:])
            try? WorkoutRepository.updateSet(editing, weightKg: kg, reps: draft.reps,
                                             rpe: .some(rpe),
                                             usesBodyweight: normalized.usesBodyweight,
                                             performedBy: .some(people(for: draft.performerID)),
                                             in: context)
            let after: [MuscleGroup: Double] = draft.performerID == nil ? exercise.volumeCredits : [:]
            postVolumeChange(date: editing.completedAt,
                             delta: after.merging(before.mapValues { -$0 }) { $0 + $1 })
            refreshLiveVolume()
        } else {
            addSet(to: exercise, weightKg: kg, reps: draft.reps, rpe: rpe, isWarmup: false,
                   usesBodyweight: draft.bodyweight, note: nil, performedBy: people(for: draft.performerID))
        }
        expandedExerciseID = exercise.id
        pendingScrollExerciseID = exercise.id
        timers.beginRest(now: Date())
        closeInlineEditor()
    }

    /// The current planned row is intentionally loggable without opening the
    /// editor. It still goes through the same repository/save path as the
    /// editor, so PRs, volume credits, rest and haptics stay consistent.
    func logPendingSet(_ pending: SessionRenderModel.PendingSetDisplay, for exercise: Exercise) {
        let defaultWeight = performerDefaults(for: exercise)
            .first { $0.performerID == pending.performerID }?.weightKg
        let weightKg = (SessionViewModel.lastSessionWeight(session: session, exercise: exercise,
                                                         performerID: pending.performerID)
            ?? pending.targetWeightKg ?? defaultWeight ?? session.prescribedLoadKg)
        let reps = pending.kind == .warmup ? pending.targetReps
            : (WorkoutEntryPreference.reps(in: session, performerID: pending.performerID) ?? pending.targetReps)
        addSet(to: exercise, weightKg: max(0, weightKg), reps: reps,
               rpe: nil, isWarmup: pending.kind == .warmup,
               usesBodyweight: isBodyweight(exercise), note: nil,
               performedBy: people(for: pending.performerID))
        expandedExerciseID = exercise.id
        pendingScrollExerciseID = exercise.id
    }
    func deleteInlineSet() {
        guard let setID = inlineEditingSetID,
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
    }
    func setPerformedBy(_ set: SetEntry, performerID: UUID?) -> Bool {
        SessionViewModel.setPerformedBy(set, performerID: performerID)
    }
    func setPerformedBy(_ set: SetEntry, person: Person) -> Bool {
        person.isMe ? set.isOwnerSet : (set.performedBy?.id == person.id)
    }
    /// One row per roster member: what THEIR next set on this exercise should be,
    /// plus their own prior-session and this-session history so the editor's
    /// History card re-derives when the selected performer changes (2026-08-19 #2,
    /// 2026-08-20 issue 3).
    func performerDefaults(for exercise: Exercise) -> [InlineEditorConfig.PerformerDefault] {
        let ctx = cache.state.contexts.first { $0.exerciseID == exercise.id }
        return rosterEntries.map { entry in
            let performerID = entry.isMe ? nil : entry.personID
            let logged = loggedReps(for: exercise, performerID: performerID)
            let resolved = resolvedSet(for: exercise, setIndex: logged.count, performerID: performerID)
            let person = performerID.flatMap(people(for:))
            let repositoryHistory = WorkoutRepository.lastTimeSets(
                for: exercise, performedBy: person, excluding: session).map(SetSample.from)
            // The cache is an optimization, not an authority. Reconcile exact
            // same-rep history with the repository before applying any estimate
            // or plate rounding; this matters for cable stacks and machines
            // whose loads are not plate increments.
            let exactRepositoryWeight = SessionViewModel.exactHistoricalWeight(
                targetReps: resolved.reps, history: repositoryHistory)
            let defaultWeight = SessionViewModel.lastSessionWeight(session: session, exercise: exercise,
                                                                   performerID: performerID)
                ?? exactRepositoryWeight ?? resolved.weightKg
            let weightBasis: PerformerSetPlanner.WeightBasis = exactRepositoryWeight != nil
                ? .exactHistory : resolved.weightBasis
            let weightKg = defaultWeight.map {
                SessionViewModel.roundedInferredWeightKg($0, unit: settings.unit,
                                                         basis: weightBasis)
            }
            let pc = ctx?.performerContexts.first { $0.performerID == performerID }
            let cachedLastTime = pc.flatMap { SessionRenderModel.lastTimeSegment(label: $0.label, sets: $0.lastTimeSets, unit: settings.unit) }
            let repositoryLastTime: String? = {
                let person = performerID.flatMap(people(for:))
                let sets = WorkoutRepository.lastTimeSets(for: exercise, performedBy: person, excluding: session)
                guard !sets.isEmpty else { return nil }
                let label = performerID == nil ? String(localized: "Me") : (person?.name ?? String(localized: "Partner"))
                return "\(label): " + sets.map { SessionRenderModel.setLineText(
                    SessionRenderModel.SetDisplay(setID: $0.id, weight: $0.weight, reps: $0.reps,
                                                  rpe: $0.rpe, isWarmup: $0.isWarmup,
                                                  usesBodyweight: $0.usesBodyweight,
                                                  isOwnerSet: $0.isOwnerSet, performedBy: nil,
                                                  isAllTimePR: false), unit: settings.unit) }.joined(separator: ", ")
            }()
            let lastTime = cachedLastTime ?? repositoryLastTime
            let lastSet = SetHistoryText.lastSetThisSession(loggedSets(for: exercise, performerID: performerID).last, unit: settings.unit)
            return InlineEditorConfig.PerformerDefault(
                performerID: performerID,
                reps: WorkoutEntryPreference.reps(in: session, performerID: performerID) ?? resolved.reps, weightKg: weightKg,
                weight: weightKg.map { Format.weightValue($0, unit: settings.unit) } ?? "",
                weightSourceText: weightSourceText(for: weightBasis,
                                                   performerID: performerID,
                                                   exerciseName: exercise.name),
                lastTimeText: lastTime, lastSetThisSession: lastSet)
        }
    }

    func loggedSets(for exercise: Exercise, performerID: UUID?) -> [SetEntry] {
        session.orderedSets.filter { $0.exercise?.id == exercise.id && !$0.isWarmup && setPerformedBy($0, performerID: performerID) }.sorted { $0.order < $1.order }
    }

    func loggedReps(for exercise: Exercise, performerID: UUID?) -> [Int] {
        loggedSets(for: exercise, performerID: performerID).map(\.reps)
    }

    /// The single resolution path shared with the session's pending rows, so the
    /// editor can never disagree with the row the user tapped to open it.
    func resolvedSet(for exercise: Exercise, setIndex: Int,
                             performerID: UUID?) -> PerformerSetPlanner.Resolved {
        let explicit = session.explicitPlannedSets(forPerformerID: performerID,
                                                   exerciseName: exercise.name)
        // A movement added ad-hoc (e.g. via "Add Exercise") has no explicit plan
        // entry, so it must fall through to its own history instead of inheriting
        // the session's legacy rep ladder (which only reflects the first planned
        // exercise). See SessionViewModel.ownerPlanContext.
        let ownerContext = SessionViewModel.ownerPlanContext(session: session,
                                                             exerciseName: exercise.name)
        var history = cache.state.performerHistory(forExerciseID: exercise.id, performerID: performerID)
        if history.repLadders.isEmpty {
            history.repLadders = WorkoutRepository.repLadderHistory(
                for: exercise, performedBy: people(for: performerID), excluding: session)
        }
        if history.firstWorkingWeightKg == nil {
            history.firstWorkingWeightKg = WorkoutRepository.firstWorkingSetWeight(
                for: exercise, performedBy: people(for: performerID), excluding: session)
        }
        if history.generalRepLadders.isEmpty {
            history.generalRepLadders = generalRepLadders[SessionRenderModel.performerKey(performerID)] ?? []
        }
        if history.weightSamples.isEmpty {
            history.weightSamples = (exercise.sets ?? [])
                .filter { $0.session?.id != session.id && !$0.isWarmup && setPerformedBy($0, performerID: performerID) }
                .map(SetSample.from)
        }
        history.lastPriorWorkingSet = WorkoutRepository.lastWorkingSet(
            for: exercise, performedBy: people(for: performerID), excluding: session)
        history.repsLoggedThisSession = loggedReps(for: exercise, performerID: performerID)
        history.lastWeightThisSessionKg = loggedSets(for: exercise, performerID: performerID).last?.weight
        // What they lifted for this movement *today* is a better starting load
        // than what they opened with last time.
        if let last = SessionViewModel.lastSessionWeight(session: session, exercise: exercise,
                                                         performerID: performerID) {
            history.firstWorkingWeightKg = last
        }
        return PerformerSetPlanner.resolve(
            setIndex: setIndex,
            performerPlan: explicit,
            ownerPlan: ownerContext.ownerPlan,
            ownerLadder: ownerContext.ownerLadder,
            isOwner: performerID == nil,
            history: history,
            formula: settings.formula)
    }

    private func weightSourceText(for basis: PerformerSetPlanner.WeightBasis,
                                  performerID: UUID?, exerciseName: String) -> String? {
        let performer = performerID.flatMap(people(for:))?.name
        switch basis {
        case .explicitPlan:
            guard performerID != nil, let performer else { return String(localized: "From your workout plan") }
            return String(localized: "From \(performer)’s workout plan")
        case .ownerPlan:
            return String(localized: "From the workout plan")
        case .currentSession:
            return String(localized: "Same load as your previous set today")
        case .lastWorkingSet:
            guard let performer else {
                return String(localized: "Using your last \(exerciseName) working set · exact load")
            }
            return String(localized: "Using \(performer)’s last \(exerciseName) working set · exact load")
        case .exactHistory:
            guard let performer else {
                return String(localized: "Matched your previous \(exerciseName) set · exact historical load")
            }
            return String(localized: "Matched \(performer)’s previous \(exerciseName) set · exact historical load")
        case .estimatedHistory:
            return WeightSuggestionCopy.source(performerName: performer, exercise: exerciseName)
        case .priorHistory:
            guard let performer else {
                return String(localized: "From your previous \(exerciseName) history · exact historical load")
            }
            return String(localized: "From \(performer)’s previous \(exerciseName) history · exact historical load")
        case .none:
            return nil
        }
    }

}
