import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    /// Live strength sessions use the redesigned set-card flow (SPEC §4.6).
    /// Manual logs and historical edits keep the existing multi-card editor.
    var usesStrengthFocusFlow: Bool {
        isActiveSession && !isManualLog
    }

    var strengthFocusSyncIdentity: String {
        let latest = session.orderedSets.map(\.updatedAt).max()?.timeIntervalSince1970 ?? 0
        let pending = cache.state.contexts.reduce(0) { $0 + $1.pendingSets.count + $1.pendingReps.count }
        let names = session.plannedExerciseNames.joined(separator: ",")
        return [
            session.id.uuidString,
            String(session.setsCount),
            String(latest),
            String(session.updatedAt.timeIntervalSince1970),
            String(pending),
            names,
            strengthFocusExerciseID?.uuidString ?? "-",
            strengthFocusEditingSetID?.uuidString ?? "-",
            strengthExtraSetExerciseID?.uuidString ?? "-",
            settings.unit.rawValue
        ].joined(separator: "|")
    }

    func strengthFocusExercise() -> Exercise? {
        if let override = strengthFocusExerciseID, let exercise = exerciseForID(override) {
            return exercise
        }
        if let target = nextPlannedTarget, let exercise = exerciseForID(target.ctx.exerciseID) {
            return exercise
        }
        // Enter-as-you-go work (no planned sets for the movement) still uses
        // its existing ghost row. A finished planned workout does not fall
        // back to a ghost or to its first exercise.
        if let context = cache.state.contexts.first(where: { !$0.hasPlannedWork }),
           let exercise = exerciseForID(context.exerciseID) {
            return exercise
        }
        return nil
    }

    /// Exercise for the Options sheet actions. During Rest after the last
    /// planned set there is no next planned exercise, but the just-logged
    /// exercise must still be the target of Swap / Add set / Remove exercise.
    var strengthOptionsExercise: Exercise? {
        if let exercise = strengthFocusExercise() { return exercise }
        guard let logged = strengthSetFlow.loggedSet else { return nil }
        return exerciseForID(logged.exerciseID)
    }

    func strengthFocusContext(for exercise: Exercise) -> SessionRenderModel.ExerciseContext? {
        cache.state.contexts.first { $0.exerciseID == exercise.id }
            ?? cache.state.contexts.first {
                ExerciseLibrary.dedupKey($0.name) == ExerciseLibrary.dedupKey(exercise.name)
            }
    }

    func strengthPending(for exercise: Exercise,
                         context: SessionRenderModel.ExerciseContext?) -> SessionRenderModel.PendingSetDisplay? {
        if let target = nextUpTarget, target.ctx.exerciseID == exercise.id {
            return target.pending
        }
        guard let context else { return nil }
        if let first = context.pendingSets.first { return first }
        if let reps = context.pendingReps.first {
            return SessionRenderModel.PendingSetDisplay(
                performerID: nil, performerName: "Me",
                setIndex: context.sets.filter { !$0.isWarmup }.count,
                targetReps: reps, targetWeightKg: nil)
        }
        return ghostPending(for: context)
    }

    func strengthTopBarSegments() -> [Double] {
        let contexts = cache.state.contexts
        guard !contexts.isEmpty else { return [] }
        return contexts.map { context in
            let working = context.sets.filter { !$0.isWarmup && $0.isOwnerSet }.count
            let pending = context.pendingSets.filter {
                $0.performerID == nil && $0.kind != .warmup
            }.count
            let planned = max(working + pending, working, 1)
            if pending == 0, working > 0 { return 1 }
            return min(1, max(0, Double(working) / Double(planned)))
        }
    }

    var strengthPlanAccessibilityLabel: String {
        let contexts = cache.state.contexts
        let done = contexts.filter { context in
            context.pendingSets.isEmpty && context.sets.contains { !$0.isWarmup && $0.isOwnerSet }
        }.count
        return String(localized: "Plan, \(done) of \(contexts.count) exercises done")
    }

    func syncStrengthFocusDraft() {
        guard let exercise = strengthFocusExercise() else {
            strengthFocusDraft = nil
            return
        }
        let context = strengthFocusContext(for: exercise)
        let editingID = strengthFocusEditingSetID
        let editingSet = editingID.flatMap { id in
            session.orderedSets.first(where: { $0.id == id })
        }
        let pending = editingSet == nil ? strengthPending(for: exercise, context: context) : nil
        let performerID: UUID?
        if let editingSet {
            performerID = (editingSet.performedBy?.isMe ?? true) ? nil : editingSet.performedBy?.id
        } else {
            performerID = pending?.performerID
        }
        guard let config = editorConfig(
            for: exercise,
            editingSetID: editingID,
            identity: editingID ?? UUID(),
            performerID: performerID,
            repsOverride: pending?.targetReps,
            sessionSets: session.orderedSets) else {
            strengthFocusDraft = nil
            return
        }
        let weightValue = Double(config.weight.replacingOccurrences(of: ",", with: ".")) ?? 0
        let explicit = !config.weight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let draft = StrengthFocusDraft(
            exerciseID: exercise.id,
            editingSetID: editingID,
            weight: weightValue,
            reps: config.reps,
            hasExplicitWeight: explicit,
            bodyweight: config.bodyweight,
            nonWeighted: config.nonWeighted,
            performerID: config.performerID,
            setNumber: config.setNumber,
            setTotal: config.setTotal,
            isBarbell: config.isBarbell,
            barWeightKg: config.barWeightKg,
            effort: config.rpe.map(Double.init),
            effortMode: lastEffortMode,
            unit: config.unit)
        strengthFocusDraft = draft
        if !strengthRestVisible,
           !strengthHowToPresented,
           strengthFocusEditingSetID == nil,
           strengthExtraSetExerciseID == nil,
           ExerciseHowToSeenStore().shouldAutoOpen(exerciseID: exercise.id, name: exercise.name) {
            strengthHowToExerciseID = exercise.id
            strengthHowToPresented = true
        }
    }

    var strengthFocusCurrentKind: SetKind {
        if let id = strengthFocusEditingSetID,
           let entry = session.orderedSets.first(where: { $0.id == id }) {
            return entry.kind
        }
        return strengthNextSetKind
    }

    func strengthHasLastTime(for draft: StrengthFocusDraft) -> Bool {
        guard let context = cache.state.contexts.first(where: { $0.exerciseID == draft.exerciseID })
        else { return false }
        return context.performerContexts.first(where: { $0.isMe })?
            .lastTimeSets.isEmpty == false
    }

    func strengthLastTimeSets(for draft: StrengthFocusDraft) -> [SessionRenderModel.SetDisplay] {
        guard let context = cache.state.contexts.first(where: { $0.exerciseID == draft.exerciseID })
        else { return [] }
        return context.performerContexts.first(where: { $0.isMe })?.lastTimeSets ?? []
    }

    func strengthPlateCaption(for draft: StrengthFocusDraft) -> String? {
        guard draft.isBarbell,
              let inventory = PlateInventoryStore().load(profileID: "barbell", unit: draft.unit),
              inventory.confirmed else { return nil }
        let barKg = draft.barWeightKg ?? 0
        let barDisplay = WorkoutMath.display(barKg, in: draft.unit)
        let barDecimal = Decimal(string: String(format: "%.4f", barDisplay)) ?? 0
        let target = Decimal(string: String(format: "%.4f", draft.weight + barDisplay)) ?? 0
        guard case .exact(let option) = PlateLoadSolver.solve(
            targetTotal: target, barWeight: barDecimal, pairs: inventory.pairs) else { return nil }
        let barText = Format.weight(barKg, unit: draft.unit, decimals: 0)
        let plates = option.perSidePlates.map {
            NSDecimalNumber(decimal: $0).stringValue
        }
        if plates.isEmpty { return String(localized: "\(barText) bar") }
        return String(localized: "\(barText) bar + \(plates.joined(separator: " + ")) per side")
    }

    func strengthStepWeight(direction: Int) {
        guard var draft = strengthFocusDraft else { return }
        let inventory = PlateInventoryStore().load(profileID: "barbell", unit: draft.unit)
        draft.adjustWeight(direction: direction, inventory: inventory)
        strengthFocusDraft = draft
        Haptics.selection()
    }

    func strengthStepReps(by delta: Int) {
        guard var draft = strengthFocusDraft else { return }
        draft.adjustReps(by: delta)
        strengthFocusDraft = draft
        Haptics.selection()
    }

    func applyStrengthWeight(_ value: Double) {
        guard var draft = strengthFocusDraft else { return }
        draft.setWeight(value)
        strengthFocusDraft = draft
    }

    func applyStrengthReps(_ value: Int) {
        guard var draft = strengthFocusDraft else { return }
        draft.setReps(value)
        strengthFocusDraft = draft
    }

    func applyStrengthLastTime(_ set: SessionRenderModel.SetDisplay) {
        guard var draft = strengthFocusDraft else { return }
        draft.setWeight(WorkoutMath.display(set.weight, in: draft.unit))
        draft.setReps(set.reps)
        strengthFocusDraft = draft
        Haptics.selection()
    }

    func applyStrengthPlateMath(plates: Double, barWeightKg: Double) {
        guard var draft = strengthFocusDraft else { return }
        draft.setWeight(plates)
        draft.barWeightKg = barWeightKg
        strengthFocusDraft = draft
        Haptics.selection()
    }

    func openStrengthHowTo(for exercise: Exercise) {
        strengthHowToExerciseID = exercise.id
        strengthHowToPresented = true
    }

    func markStrengthHowToSeen() {
        guard let exercise = strengthHowToExercise() else { return }
        ExerciseHowToSeenStore().markSeen(exerciseID: exercise.id, name: exercise.name)
    }

    func strengthHowToExercise() -> Exercise? {
        if let id = strengthHowToExerciseID, let exercise = exerciseForID(id) {
            return exercise
        }
        return strengthFocusExercise()
    }

    func logStrengthFocusSet() {
        guard let draft = strengthFocusDraft,
              let exercise = strengthFocusExercise() else { return }
        let enteredText = draft.nonWeighted ? "0" : draft.weightDisplayText
        let enteredKg = SessionViewModel.canonicalKg(
            input: enteredText, unit: draft.unit, plateRounding: settings.plateRounding)
        let normalized = SessionViewModel.normalizedSetEntry(
            exercise: exercise, requestedWeightKg: enteredKg,
            requestedUsesBodyweight: draft.bodyweight)
        if let editingID = draft.editingSetID,
           let editing = session.orderedSets.first(where: { $0.id == editingID }) {
            try? WorkoutRepository.updateSet(
                editing, weightKg: normalized.weightKg, reps: draft.reps,
                rpe: .some(draft.effort), usesBodyweight: .some(normalized.usesBodyweight),
                performedBy: .some(people(for: draft.performerID)),
                barWeightKg: draft.isBarbell ? draft.barWeightKg : nil,
                in: context)
            refreshLiveVolume()
            recordActivity()
            setLoggedRevision &+= 1
            Haptics.selection()
            strengthFocusEditingSetID = nil
            strengthFocusDraft = nil
            strengthFocusExerciseID = nil
            strengthExtraSetExerciseID = nil
            return
        }
        let kind = strengthNextSetKind
        // The final planned working set has no timed rest (TransitionRestResolver
        // returns nil after the last exercise), but SPEC §4.6/§9.2 still routes
        // it through Rest so effort and Finish workout (with Delete workout) are reachable.
        let isFinalPlannedWorkingSet = StrengthSetFlowRouter.isFinalPlannedWorkingSet(
            contexts: cache.state.contexts,
            performerID: draft.performerID,
            kind: kind)
        guard let saved = addSet(
            to: exercise, weightKg: normalized.weightKg, reps: draft.reps,
            rpe: nil, isWarmup: kind == .warmup,
            usesBodyweight: normalized.usesBodyweight, note: nil,
            performedBy: people(for: draft.performerID), kind: kind,
            barWeightKg: draft.isBarbell ? draft.barWeightKg : nil) else { return }
        strengthNextSetKind = .working
        beginQuickLogUndo(setID: saved.id, exerciseName: exercise.name,
                          weightKg: saved.effectiveLoadKg, reps: saved.reps)
        let nextNumber = draft.setNumber + 1
        let nextTotal = max(draft.setTotal, nextNumber)
        if isFinalPlannedWorkingSet, settings.autoStartRest, !rest.isRunning {
            // Rest is shown after the final planned set (SPEC §4.6); the timer
            // uses the ordinary rest length while the primary action is Finish.
            rest.start(seconds: settings.restSeconds)
            syncRestEnd(to: rest.endsAt)
        }
        let phase = strengthSetFlow.logSet(
            setID: saved.id, exerciseID: exercise.id, exerciseName: exercise.name,
            weightKg: saved.effectiveLoadKg, reps: saved.reps,
            restRunning: rest.isRunning || isFinalPlannedWorkingSet,
            nextSetNumber: nextNumber, nextSetTotal: nextTotal)
        strengthFocusDraft = nil
        strengthFocusEditingSetID = nil
        strengthExtraSetExerciseID = nil
        if phase == .rest {
            strengthRestVisible = true
        } else {
            strengthRestVisible = false
            strengthFocusExerciseID = nil
            maybePromptStrengthCompletion()
        }
    }

    func maybePromptStrengthCompletion() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled, isActiveSession, !strengthRestVisible,
                  strengthFocusDraft == nil, nextPlannedTarget == nil,
                  !isEmptySession else { return }
            showWorkoutCompletePrompt = true
        }
    }

    var strengthNextRestSetTitle: String {
        if let target = nextPlannedTarget {
            return "Start set \(target.ctx.workingSetNumber(for: target.pending))"
        }
        return String(localized: "Finish workout")
    }

    func startStrengthNextSet() {
        rest.skip()
        syncRestEnd(to: nil)
        timers.beginWork(now: Date())
        strengthRestVisible = false
        strengthSetFlow.advanceToNextSet()
        strengthFocusExerciseID = nil
        strengthFocusEditingSetID = nil
        strengthExtraSetExerciseID = nil
        strengthFocusDraft = nil
        if nextPlannedTarget == nil {
            maybePromptStrengthCompletion()
        } else {
            refreshStrengthFocusDraftSoon()
        }
    }

    func selectStrengthRestEffort(_ choice: RestEffortChoice) {
        strengthSetFlow.selectEffort(choice, mode: lastEffortMode)
        guard let logged = strengthSetFlow.loggedSet,
              let rpe = logged.effortRPE,
              let entry = session.orderedSets.first(where: { $0.id == logged.setID }) else { return }
        try? WorkoutRepository.updateSet(entry, rpe: .some(Optional(rpe)), in: context)
        recordActivity()
        Haptics.selection()
    }

    func setStrengthEffortMode(_ mode: WatchEffortMode) {
        lastEffortMode = mode
        Haptics.selection()
    }

    func strengthRestNextSetText(_ logged: LoggedSetRestState) -> String {
        let nextPerformer: String? = hasPartners ? partnerNextTurn?.name ?? partnerCurrentTurn?.name : nil
        let base: String
        if let target = nextPlannedTarget,
           target.ctx.exerciseID == logged.exerciseID,
           let exercise = exerciseForID(target.ctx.exerciseID) {
            let number = target.ctx.workingSetNumber(for: target.pending)
            let load: String
            if let kg = target.pending.targetWeightKg, kg > 0.001 {
                load = SessionViewModel.isNonWeighted(exercise)
                    ? "—" : Format.weightValue(kg, unit: settings.unit)
            } else {
                load = isBodyweight(exercise) ? "BW" : "—"
            }
            base = "Set \(number) · \(load) × \(target.pending.targetReps)"
        } else {
            let load = logged.weightKg <= 0.001
                ? "BW" : Format.weightValue(logged.weightKg, unit: settings.unit)
            base = "Set \(max(1, logged.nextSetNumber - 1)) · \(load) × \(logged.reps)"
        }
        return nextPerformer.map { "\($0) · \(base)" } ?? base
    }
}
