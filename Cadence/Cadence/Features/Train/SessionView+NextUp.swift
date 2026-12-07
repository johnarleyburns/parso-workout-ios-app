import SwiftUI
import SwiftData
import UIKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {

    // MARK: Policy adapter (one-tap logging + R3 prefill precedence)

    func quickLogAction(_ pending: SessionRenderModel.PendingSetDisplay,
                        exercise: Exercise) -> QuickLogPolicy.Action {
        let pid = pending.performerID
        let isWarm = pending.kind == .warmup
        let lanePlan: [PlannedSetPrescription]
        if let explicit = session.explicitPlannedSets(forPerformerID: pid,
                                                      exerciseName: exercise.name) {
            lanePlan = explicit
        } else if pid == nil {
            lanePlan = session.plannedPrescriptions(forPerformerID: nil)
                .first { $0.exerciseName.caseInsensitiveCompare(exercise.name) == .orderedSame }?
                .sets ?? []
        } else {
            // A partner with no plan of their own follows their own history; the
            // owner's plan is not silently applied to their load.
            lanePlan = []
        }
        let lane = lanePlan.filter {
            ($0.isWarmup || $0.kind == .warmup) == isWarm
        }
        let done = session.orderedSets.filter {
            $0.exercise?.id == exercise.id && $0.isWarmup == isWarm
                && setPerformedBy($0, performerID: pid)
        }.count
        var laneTargets = lane.map(\.targetWeightKg)
        // A render-resolved load (notably a ghost row) fills a planned row whose
        // target load is absent; a genuinely unknown partner load stays nil.
        if laneTargets.indices.contains(done),
           laneTargets[done] == nil,
           let target = pending.targetWeightKg, target > 0 {
            laneTargets[done] = target
        }
        let defaults = performerDefaults(for: exercise).first { $0.performerID == pid }
        return QuickLogPolicy.action(for: .init(
            plannedTargetsKg: lane.isEmpty ? [pending.targetWeightKg] : laneTargets,
            completedOfKind: lane.isEmpty ? 0 : done,
            targetReps: pending.targetReps,
            repsOverride: WorkoutEntryPreference.reps(in: session, performerID: pid),
            // Filters warm-ups, so a 40 kg ramp row can never prefill 80 kg.
            lastWorkingWeightKg: loggedSets(for: exercise, performerID: pid).last?.weight,
            resolvedDefaultKg: defaults?.weightKg,
            isWarmup: isWarm,
            isNonWeighted: SessionViewModel.isNonWeighted(exercise),
            isBodyweight: isBodyweight(exercise)))
    }

    func logPendingSetV2(_ pending: SessionRenderModel.PendingSetDisplay, for exercise: Exercise) {
        guard case .logNow(let kg, let reps) = quickLogAction(pending, exercise: exercise) else {
            openInlineEditor(for: exercise, repsOverride: pending.targetReps,
                             performerID: pending.performerID)
            return
        }
        let contextBeforeLog = cache.state.contexts.first {
            $0.exerciseID == exercise.id
        }
        let wasFinalPending = (contextBeforeLog?.pendingSets.count ?? 1) <= 1
        guard let set = addSet(to: exercise, weightKg: kg, reps: reps, rpe: nil,
                               isWarmup: pending.kind == .warmup,
                               usesBodyweight: isBodyweight(exercise), note: nil,
                               performedBy: people(for: pending.performerID),
                               kind: pending.kind) else { return }
        beginQuickLogUndo(setID: set.id, exerciseName: exercise.name,
                          weightKg: set.effectiveLoadKg, reps: reps)
        if wasFinalPending {
            advanceAfterLoggingExercise(exercise)
        } else {
            expandedExerciseID = exercise.id
            pendingScrollExerciseID = exercise.id
        }
    }

    /// The phone's one-tap check advances the workout: next pending set in the
    /// same exercise, then the first set of the next exercise, then (only on the
    /// true final set) the shared End Workout confirmation.
    func advanceAfterLoggingExercise(_ exercise: Exercise) {
        let contexts = cache.state.contexts
        guard let index = contexts.firstIndex(where: { $0.exerciseID == exercise.id }) else {
            expandedExerciseID = exercise.id
            return
        }
        let next = contexts[(index + 1)...].first { !$0.pendingSets.isEmpty }
            ?? contexts[..<index].first { !$0.pendingSets.isEmpty }
        if let next {
            expandedExerciseID = next.exerciseID
            pendingScrollExerciseID = next.exerciseID
        } else {
            expandedExerciseID = nil
            if active.strengthSession?.id == session.id {
                showWorkoutCompletePrompt = true
            }
        }
    }

    /// The completion prompt's Add Exercise action. The picker is presented
    /// after the dialog finishes dismissing so SwiftUI never drops it.
    func addExerciseAfterCompletionPrompt() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            pickerPresented = true
        }
    }

    // MARK: Next-up dock

    var nextUpTarget: (ctx: SessionRenderModel.ExerciseContext,
                       pending: SessionRenderModel.PendingSetDisplay)? {
        for ctx in cache.state.contexts where !ctx.pendingSets.isEmpty {
            if let pending = ctx.pendingSets.first { return (ctx, pending) }
        }
        for ctx in cache.state.contexts where !ctx.pendingReps.isEmpty {
            if let reps = ctx.pendingReps.first {
                let index = ctx.sets.filter { !$0.isWarmup }.count
                return (ctx, SessionRenderModel.PendingSetDisplay(
                    performerID: nil, performerName: "Me", setIndex: index,
                    targetReps: reps, targetWeightKg: nil))
            }
        }
        for ctx in cache.state.contexts {
            if let ghost = ghostPending(for: ctx) { return (ctx, ghost) }
        }
        return nil
    }

    var nextUpDockPresentation: (presentation: NextUpDockPresenter.Presentation, tint: Color)? {
        guard let target = nextUpTarget,
              let exercise = exerciseForID(target.ctx.exerciseID) else { return nil }
        let performerName = nextUpPerformerName(target.pending)
        let presentation = NextUpDockPresenter.make(
            exerciseName: target.ctx.name.localizedExerciseName,
            setNumber: target.ctx.workingSetNumber(for: target.pending),
            performerName: performerName,
            loadText: loadText(target.pending, exercise: exercise),
            reps: target.pending.targetReps,
            action: quickLogAction(target.pending, exercise: exercise))
        let ids = rosterEntries.compactMap { $0.isMe ? nil : $0.personID }
        let tint = PartnerPalette.color(for: target.pending.performerID, among: ids)
        return (presentation, tint)
    }

    var restNextUpText: String? {
        guard let target = nextUpTarget,
              let exercise = exerciseForID(target.ctx.exerciseID) else { return nil }
        return NextUpDockPresenter.restDetail(
            exerciseName: target.ctx.name.localizedExerciseName,
            setNumber: target.ctx.workingSetNumber(for: target.pending),
            performerName: nextUpPerformerName(target.pending),
            loadText: loadText(target.pending, exercise: exercise),
            reps: target.pending.targetReps)
    }

    /// In a partner workout even the owner's turn is named: "Log for Me" (never
    /// the ambiguous "Log set"). Solo keeps the shorter copy.
    private func nextUpPerformerName(_ pending: SessionRenderModel.PendingSetDisplay) -> String? {
        guard hasPartners else { return nil }
        return pending.performerID == nil ? "Me" : pending.performerName
    }

    func logNextUp() {
        guard let target = nextUpTarget, let exercise = exerciseForID(target.ctx.exerciseID) else { return }
        logPendingSetV2(target.pending, for: exercise)
    }

    func loadText(_ pending: SessionRenderModel.PendingSetDisplay, exercise: Exercise) -> String {
        guard let kg = pending.targetWeightKg else { return "—" }
        if SessionViewModel.isNonWeighted(exercise) { return "—" }
        if kg <= 0.001 { return isBodyweight(exercise) ? "BW" : "—" }
        return Format.weight(kg, unit: settings.unit)
    }

    // MARK: Ghost row (R4)

    func ghostPending(for ctx: SessionRenderModel.ExerciseContext) -> SessionRenderModel.PendingSetDisplay? {
        guard ctx.pendingSets.isEmpty,
              ctx.pendingReps.isEmpty,
              let exercise = exerciseForID(ctx.exerciseID),
              !SessionViewModel.isNonWeighted(exercise) else { return nil }
        let working = ctx.sets.filter { !$0.isWarmup }
        let order: [UUID?] = rosterEntries.map { $0.isMe ? nil : $0.personID }
        let lastID: UUID? = working.last.flatMap {
            $0.isOwnerSet ? nil : $0.performedBy?.personID
        }
        let nextID = SetAlternation.nextPerformerID(
            pendingSets: [], rosterOrder: order,
            lastLoggedPerformerID: lastID, hasLoggedWorkingSet: !working.isEmpty)
        let thisSession = working.last { setDisplayPerformedBy($0, performerID: nextID) }
        let lastWorkout = ctx.performerContexts
            .first { $0.performerID == nextID }?.lastPriorWorkingSet
        guard let ghost = QuickLogPolicy.ghost(
            lastThisSession: thisSession.map {
                .init(weightKg: $0.weight, reps: $0.reps)
            },
            lastWorkout: lastWorkout.map {
                .init(weightKg: $0.weight, reps: $0.reps)
            }) else { return nil }
        let name = nextID.flatMap { id in rosterEntries.first { $0.personID == id }?.name } ?? "Me"
        let reps = WorkoutEntryPreference.reps(in: session, performerID: nextID)
            ?? ghost.values.reps
        let completed = working.filter { setDisplayPerformedBy($0, performerID: nextID) }.count
        return SessionRenderModel.PendingSetDisplay(
            performerID: nextID, performerName: name, setIndex: completed,
            targetReps: reps, targetWeightKg: ghost.values.weightKg)
    }

    private func setDisplayPerformedBy(_ set: SessionRenderModel.SetDisplay,
                                       performerID: UUID?) -> Bool {
        performerID == nil ? set.isOwnerSet : set.performedBy?.personID == performerID
    }

    // MARK: Set type (R6)

    func updateSetKind(_ set: SessionRenderModel.SetDisplay, kind: SetKind) {
        guard let entry = session.orderedSets.first(where: { $0.id == set.setID }) else { return }
        let before: [MuscleGroup: Double] = entry.isWarmup || !entry.isOwnerSet
            ? [:] : (entry.exercise?.volumeCredits ?? [:])
        do {
            try WorkoutRepository.updateSet(entry, isWarmup: kind == .warmup, kind: kind,
                                            in: context)
        } catch {
            return
        }
        let after: [MuscleGroup: Double] = kind == .warmup || !entry.isOwnerSet
            ? [:] : (entry.exercise?.volumeCredits ?? [:])
        let delta = after.merging(before.mapValues { -$0 }) { $0 + $1 }
        postVolumeChange(date: entry.completedAt, delta: delta)
        refreshLiveVolume()
        if kind == .drop, rest.isRunning,
           session.orderedSets.last?.id == entry.id {
            rest.skip()
            syncRestAlarm(to: nil)
        }
        recordActivity()
        setLoggedRevision &+= 1
    }

    // MARK: Partner rest + superset hand-off (R5/R8)

    func restSecondsAfterLoggedSet(base: Int, exercise: Exercise, performerID: UUID?) -> Int {
        guard hasPartners else { return base }
        let order: [UUID?] = rosterEntries.map { $0.isMe ? nil : $0.personID }
        guard order.count > 1, let loggedIndex = order.firstIndex(of: performerID) else {
            return base
        }
        var anyPlan = false
        var nextIndex: Int?
        for step in 1...order.count {
            let idx = (loggedIndex + step) % order.count
            let planned = workingPlanCount(exercise, performerID: order[idx])
            guard planned > 0 else { continue }
            anyPlan = true
            if completedSetCount(exercise, performerID: order[idx]) < planned {
                nextIndex = idx
                break
            }
        }
        // Ad-hoc partner work still rotates; a hand-off is not rest for anyone.
        if !anyPlan { nextIndex = (loggedIndex + 1) % order.count }
        guard let nextIndex else { return base }
        return PartnerRestPolicy.restSeconds(base: base, loggedIndex: loggedIndex,
                                             nextIndex: nextIndex, sameExercise: true)
    }

    func workingPlanCount(_ exercise: Exercise, performerID: UUID?) -> Int {
        (session.plannedPrescriptions(forPerformerID: performerID)
            .first { $0.exerciseName.caseInsensitiveCompare(exercise.name) == .orderedSame }?
            .sets ?? [])
            .filter { !$0.isWarmup && $0.kind != .warmup }.count
    }

    private func completedSetCount(_ exercise: Exercise, performerID: UUID?) -> Int {
        session.orderedSets.filter {
            $0.exercise?.id == exercise.id && !$0.isWarmup
                && setPerformedBy($0, performerID: performerID)
        }.count
    }

    func nextSupersetExercise(after exercise: Exercise, performerID: UUID?) -> Exercise? {
        let prescriptions = session.plannedPrescriptions(forPerformerID: performerID)
        guard let index = prescriptions.firstIndex(where: {
            $0.exerciseName.caseInsensitiveCompare(exercise.name) == .orderedSame
        }), let group = prescriptions[index].supersetGroup, !group.isEmpty else { return nil }
        guard let partner = prescriptions[(index + 1)...].first(where: {
            $0.supersetGroup == group
        }) else { return nil }
        return session.exercisesInOrder.first {
            $0.name.caseInsensitiveCompare(partner.exerciseName) == .orderedSame
        }
    }

    // MARK: Unplanned list footer

    @ViewBuilder
    var addExerciseSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                pickerPresented = true
            } label: {
                Label("Add exercise", systemImage: "plus")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("session.addExercise")
            .accessibilityHint("Choose another movement for this workout.")

            if !recentExerciseNames.isEmpty {
                Text("Recent")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 8) {
                    Picker("Recent exercise", selection: Binding(
                        get: { recentExerciseSelection ?? recentExerciseNames.first ?? "" },
                        set: { recentExerciseSelection = $0 })) {
                        ForEach(recentExerciseNames, id: \.self) { name in
                            Text(name.localizedExerciseName).tag(name)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("session.recentExercise.picker")

                    Button {
                        let name = recentExerciseSelection ?? recentExerciseNames.first
                        if let name { addRecentExercise(named: name) }
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Add selected recent exercise")
                    .accessibilityIdentifier("session.recentExercise.add")
                }
            }
        }
        .padding(.top, 4)
    }

    func addRecentExercise(named name: String) {
        guard let exercise = try? WorkoutRepository.findOrCreateExercise(named: name, in: context) else {
            return
        }
        handleExercisePickerSelection(exercise)
        expandedExerciseID = exercise.id
        pendingScrollExerciseID = exercise.id
    }

    // MARK: Undo

    func beginQuickLogUndo(setID: UUID, exerciseName: String, weightKg: Double, reps: Int) {
        let load = weightKg <= 0.001 ? "BW" : Format.weight(weightKg, unit: settings.unit)
        let label = "\(exerciseName) · \(load) × \(reps)"
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
            quickLogUndo = QuickLogUndo(setID: setID, label: label)
        }
    }

    func undoQuickLog(_ undo: QuickLogUndo) {
        guard let entry = session.orderedSets.first(where: { $0.id == undo.setID }) else {
            quickLogUndo = nil
            return
        }
        let delta: [MuscleGroup: Double] = entry.isWarmup || !entry.isOwnerSet
            ? [:] : (entry.exercise?.volumeCredits ?? [:]).mapValues { -$0 }
        let completedAt = entry.completedAt
        do {
            try WorkoutRepository.deleteSet(entry, keepExercisePlanned: true, in: context)
        } catch {
            return
        }
        postVolumeChange(date: completedAt, delta: delta)
        refreshLiveVolume()
        rest.skip()
        syncRestAlarm(to: nil)
        prMoment = nil
        prEvent = nil
        recordActivity()
        setLoggedRevision &+= 1
        withAnimation { quickLogUndo = nil }
        UIAccessibility.post(notification: .announcement,
                             argument: String(localized: "Set removed."))
    }
}
