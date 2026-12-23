import SwiftUI
import UIKit
import CoreTransferable
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {

    /// Warm only the current (or inspected) lift and the next lift so a long
    /// plan never decodes the entire catalog up front.
    func preloadCurrentAndNextExerciseMedia() {
        let contexts = cache.state.contexts
        guard !contexts.isEmpty else { return }
        let currentIndex = expandedExerciseID.flatMap { id in
            contexts.firstIndex(where: { $0.exerciseID == id })
        } ?? 0
        let selected = [currentIndex, currentIndex + 1].compactMap { index -> SessionRenderModel.ExerciseContext? in
            contexts.indices.contains(index) ? contexts[index] : nil
        }
        let scale = Double(UITraitCollection.current.displayScale)
        let requests = selected.flatMap { ctx -> [ExerciseImageSlotRequest] in
            let exercise = exerciseForID(ctx.exerciseID) ?? plannedExerciseIndex[ctx.name]
            let name = exercise?.imageName
                ?? ExerciseLibrary.byName[ctx.name.lowercased()]?.imageName
            let count = exercise?.customPhotoData.count ?? 0
            return (0..<2).map { position in
                ExerciseImageSlotRequest.photo(
                    slotID: "session.preload.\(ctx.exerciseID.uuidString)",
                    exerciseID: exercise?.id ?? ctx.exerciseID,
                    imageName: name,
                    customPhotoCount: count,
                    position: position,
                    pointWidth: 161,
                    pointHeight: 107,
                    scale: scale)
            }
        }
        ExerciseImagePipeline.shared.preload(requests, container: context.container)
    }

    /// The exercise whose pending set is being logged. Inspection never changes
    /// this value; only the set editor and model transitions do.
    var activeExerciseID: UUID? {
        if let inlineExerciseID { return inlineExerciseID }
        return nextUpTarget?.ctx.exerciseID
    }

    /// Exactly one row is expanded: an inspected row when present, otherwise
    /// the active logging row.
    var expandedExerciseID: UUID? {
        inspectedExerciseID ?? activeExerciseID
    }

    func toggleInspection(_ exerciseID: UUID) {
        // Tapping the active row (or collapsing the inspected row) clears the
        // inspection so the active logging row is the one shown expanded again.
        let next: UUID? = (inspectedExerciseID == exerciseID || exerciseID == activeExerciseID)
            ? nil : exerciseID
        if reduceMotion {
            inspectedExerciseID = next
        } else {
            withAnimation(CadenceMotion.emphasis) { inspectedExerciseID = next }
        }
        Haptics.selection()
    }

    func prMomentCard(_ moment: PRMoment) -> some View {
        let takeover = prEvent.map {
            PRMomentPresenter.takeover(for: $0, unit: settings.unit,
                                       performerName: moment.performerName)
        }
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "trophy.fill")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.achievementText)
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : setLoggedRevision)
                VStack(alignment: .leading, spacing: 2) {
                    Text(takeover?.headline ?? moment.headline).cadenceFont(.bodySemibold)
                    Text(takeover?.exerciseName ?? moment.context)
                        .cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
                }
                Spacer(minLength: 4)
            }
            if let takeover {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("New").cadenceFont(.captionSemibold).foregroundStyle(CadenceTheme.textSecondary)
                        Text(takeover.newValue).cadenceFont(.titleMonospaced)
                    }
                    if let previous = takeover.previousValue {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Previous").cadenceFont(.captionSemibold).foregroundStyle(CadenceTheme.textSecondary)
                            Text(previous).cadenceFont(.bodyMonospaced)
                        }
                    }
                    Spacer(minLength: 4)
                    Text(takeover.ruleLabel).cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
                if let improvement = takeover.improvement {
                    Text(improvement).cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.achievementText)
                }
            } else {
                Text(moment.context).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            }
            HStack(spacing: 10) {
                if let event = prEvent {
                    ShareLink(item: PRSharePayload(event: event, unit: settings.unit),
                              preview: SharePreview("\(event.exerciseName) PR")) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
                Button("Keep going") { prMoment = nil; prEvent = nil }
                    .buttonStyle(.borderedProminent)
                    .tint(CadenceTheme.accent)
                    .frame(maxWidth: .infinity)
            }
        }
        .cadenceCard(.hero)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.prMoment")
    }

    @ViewBuilder
    func exerciseCardView(for ctx: SessionRenderModel.ExerciseContext,
                          forcedExpansion: Bool = false) -> some View {
        let isActive = inlineExerciseID == ctx.exerciseID
        let exercise = exerciseForID(ctx.exerciseID)

        ExerciseCardView(
            context: ctx,
            prSetIDs: cache.state.prSetIDs,
            roster: rosterEntries,
            hasPartners: hasPartners,
            unit: settings.unit,
            prRule: settings.prRule,
            prescriptionText: exercise.map { prescription(for: $0.name) } ?? nil,
            plannedSetsText: SessionViewModel.plannedSetsLine(
                session: session, exerciseName: ctx.name, unit: settings.unit),
            isExpanded: forcedExpansion || expandedExerciseID == ctx.exerciseID,
            isCurrent: inlineExerciseID == ctx.exerciseID ||
                (inlineExerciseID == nil &&
                 cache.state.contexts.first(where: { !$0.pendingSets.isEmpty || !$0.pendingReps.isEmpty })?.exerciseID == ctx.exerciseID),
            compactSummary: compactSummary(for: ctx),
            rotorNamespace: sessionRotorNamespace,
            onToggleExpansion: {
                toggleInspection(ctx.exerciseID)
            },
            isInlineActive: isActive,
            inlineEditingSetID: inlineEditingSetID,
            isNonWeighted: exercise.map(SessionViewModel.isNonWeighted) ?? false,
            wouldBePR: { [cache] kg, reps in
                cache.state.wouldBePR(weightKg: kg, reps: reps, isWarmup: false,
                                      rule: settings.prRule, formula: settings.formula,
                                      for: ctx.exerciseID)
            },
            onTapSet: { set in
                inspectedExerciseID = nil
                guard let ex = exerciseForID(ctx.exerciseID) else { return }
                openInlineEditor(for: ex, editingSetID: set.setID)
            },
            onTapPending: { pending in
                inspectedExerciseID = nil
                guard let ex = exerciseForID(ctx.exerciseID) else { return }
                openInlineEditor(for: ex, repsOverride: pending.targetReps, performerID: pending.performerID)
            },
            onQuickLog: { pending in
                inspectedExerciseID = nil
                guard let ex = exerciseForID(ctx.exerciseID) else { return }
                logPendingSetV2(pending, for: ex)
            },
            quickLogAction: { pending in
                exerciseForID(ctx.exerciseID).map { quickLogAction(pending, exercise: $0) } ?? .editFirst
            },
            onSetKind: { set, kind in
                updateSetKind(set, kind: kind)
            },
            ghost: ghostPending(for: ctx),
            onRepeat: {
                guard let ex = exerciseForID(ctx.exerciseID) else { return }
                let sets = session.orderedSets.filter { $0.exercise?.id == ex.id }
                // In a partner workout, the interleaved pending queue is the
                // source of truth for whose turn it is. Never fall back to a
                // different performer's last set: that silently copies the
                // owner's set onto a partner when the partner has not logged
                // this exercise yet.
                let fallbackPerformerID = nextPerson(for: ex).flatMap { $0.isMe ? nil : $0.id }
                let performerID = SetAlternation.performerForRepeat(
                    pendingSets: ctx.pendingSets,
                    fallbackPerformerID: fallbackPerformerID)
                guard let last = sets.last(where: {
                    setPerformedBy($0, performerID: performerID)
                }) else { return }
                addSet(to: ex, weightKg: last.weight, reps: last.reps, rpe: last.rpe,
                       isWarmup: last.isWarmup, usesBodyweight: last.usesBodyweight,
                       note: nil, performedBy: people(for: performerID))
            },
            onAddSet: {
                guard let ex = exerciseForID(ctx.exerciseID) else { return }
                openInlineEditor(for: ex)
            },
            onChangeExercise: {
                if let ex = exerciseForID(ctx.exerciseID) { swapTarget = .logged(exerciseID: ex.id) }
            },
            onRemoveExercise: {
                if let ex = exerciseForID(ctx.exerciseID) { exerciseToRemove = ex }
            },
            onInfo: {
                if let ex = exerciseForID(ctx.exerciseID) { detailExercise = ex }
            },
            exercise: exerciseForID(ctx.exerciseID),
            onDeleteSet: { set in
                guard let entry = session.orderedSets.first(where: { $0.id == set.setID }) else { return }
                try? WorkoutRepository.deleteSet(entry, keepExercisePlanned: true, in: context)
                recordActivity()
            },
            onCancelInline: { closeInlineEditor() },
            onActivity: { recordActivity() }
        )
    }
}
