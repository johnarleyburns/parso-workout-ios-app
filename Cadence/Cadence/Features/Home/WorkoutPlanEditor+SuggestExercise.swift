import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WorkoutPlanEditor {
    /// One Add Exercise entry point, now the "+" in the trailing toolbar.
    /// History/catalog reads run on a background ModelContext; only settings
    /// values and the small volume map are prepared on the main actor.
    func suggestExercise() {
        let container = modelContext.container
        let appSettings = settings
        let existingNames = plan.exercises.map(\.name)
        let allocated = planAllocatedVolume()
        Task { @MainActor in
            let request = await SuggestedExerciseRequestFactory.makeAsync(
                container: container,
                settings: appSettings,
                style: .personalized,
                existingExerciseNames: existingNames,
                alreadyAllocatedByMuscle: allocated)
            guard !Task.isCancelled else { return }
            if let request {
                suggestExerciseRequest = request
            } else {
                suggestExerciseFailed = true
            }
        }
    }

    func planAllocatedVolume() -> [String: Double] {
        let prescriptions = plan.exercises.map { exercise in
            PlannedExercisePrescription(
                exerciseName: exercise.name,
                sets: exercise.sets.map { set in
                    PlannedSetPrescription(targetReps: set.targetReps,
                                            targetWeightKg: set.targetWeight)
                })
        }
        return LiveWorkoutVolumeCalculator.plannedTotals(
            prescriptions, creditsByName: planVolumeCreditsByName())
            .reduce(into: [:]) { $0[$1.key.rawValue] = $1.value }
    }

    func addSuggestedExercise(_ suggestion: SuggestedWorkoutExercise) {
        let sets = (0..<suggestion.plannedSets).map { _ in
            EditableSet(targetReps: suggestion.repRange.lowerBound, targetWeight: nil)
        }
        // Adding an exercise must never flip the plan into an editing mode.
        plan.exercises.append(EditableExercise(name: suggestion.name, sets: sets, notes: ""))
        // Keep the new row consistent with the user's real history, exactly as
        // the initial generated plan does.
        seededHistoryNames.remove(suggestion.name)
        seedMissingSuggestedHistory()
        seedPlanWeights()
        resolvePartnerPlans()
        seedPlanWeights()
        refreshLastTimeTexts()
    }

    /// Excluding a movement from a saved or custom plan used to only affect
    /// future suggestions, so the row stayed exactly as it was. Ask the same
    /// single-exercise solver the Add Exercise sheet uses for a replacement
    /// that fits the remaining allocation, then swap it into the same slot.
    @MainActor
    func replaceExcludedExercise(rowID: UUID) async {
        guard plan.exercises.contains(where: { $0.id == rowID }) else { return }
        isRegeneratingAfterExclusion = true
        defer { isRegeneratingAfterExclusion = false }
        guard let request = await SuggestedExerciseRequestFactory.makeAsync(
            container: modelContext.container,
            settings: settings,
            style: .personalized,
            existingExerciseNames: plan.exercises.map(\.name),
            alreadyAllocatedByMuscle: planAllocatedVolume()
        ) else {
            regenerationFailed = true
            return
        }
        let input = request.input
        let style = request.style
        let allocated = request.alreadyAllocatedByMuscle
        let excluded = request.excludingCandidateIDs
        let priority = request.priorityMuscle
        let replacement = await Task.detached(priority: .userInitiated) {
            SuggestedWorkoutGenerator.suggestSingleExercise(
                input: input,
                style: style,
                alreadyAllocatedByMuscle: allocated,
                excludingCandidateIDs: excluded,
                allowPersonalizedFallback: true,
                priorityMuscle: priority)
        }.value
        guard let replacement,
              let index = plan.exercises.firstIndex(where: { $0.id == rowID }) else {
            regenerationFailed = true
            return
        }
        plan.exercises[index].name = replacement.name
        // The replacement has its own history; never inherit the excluded
        // movement's loads.
        plan.exercises[index].sets = plan.exercises[index].sets.map { set in
            guard set.loadMode == .straight else { return set }
            var updated = set
            updated.targetWeight = nil
            return updated
        }
        seededHistoryNames.remove(replacement.name)
        seedMissingSuggestedHistory()
        seedPlanWeights()
        resolvePartnerPlans()
        seedPlanWeights()
        refreshLastTimeTexts()
    }
}
