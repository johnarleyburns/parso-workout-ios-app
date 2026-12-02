import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    /// Gathers the CURRENT exercise's live Coach says input. Every value comes
    /// from the render cache or the in-memory session; this path never scans the
    /// repository, so logging a set cannot stall the UI. Returns nil only for
    /// manual-log sessions, which hide the card.
    var liveStrengthCoachSaysInput: LiveInsightInput? {
        guard !isManualLog else { return nil }
        let contexts = cache.state.contexts
        let current = contexts.first(where: { !$0.pendingSets.isEmpty })
            ?? contexts.first(where: { context in
                context.sets.contains { $0.isOwnerSet && !$0.isWarmup }
            })
        let exercise = current.flatMap { exerciseForID($0.exerciseID) }
        let owner = current?.performerContexts.first(where: \.isMe)
        let today = (current?.sets ?? [])
            .filter { $0.isOwnerSet && !$0.isWarmup }
            .map { SetSample(weight: $0.weight, reps: $0.reps, date: session.date) }
        let lastTime = (owner?.lastTimeSets ?? [])
            .filter { !$0.isWarmup }
            .map { SetSample(weight: $0.weight, reps: $0.reps, date: session.date) }
        let ownerWorking = session.orderedSets.filter {
            $0.isOwnerSet && !$0.isWarmup && $0.reps > 0
        }

        return LiveInsightInputBuilder.make(
            exerciseName: current?.name ?? session.plannedExerciseNames.first ?? "Workout",
            unit: settings.unit,
            today: today,
            lastTime: lastTime,
            priorSamples: owner?.priorSamples ?? [],
            sessionDate: session.date,
            pendingOwnerSets: current?.pendingSets.filter { $0.performerID == nil }.count ?? 0,
            primaryMuscle: exercise.flatMap { MuscleGroup.canonicalize($0.primaryMuscles).first },
            weeklyMuscleSets: liveVolumeState.weekly,
            workoutsThisWeek: weeklyWorkoutCount,
            sessionWorkingSets: ownerWorking.count,
            sessionVolumeKg: session.totalVolume,
            formula: settings.formula)
    }
}
