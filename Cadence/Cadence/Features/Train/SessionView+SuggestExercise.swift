import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension SessionView {
    /// Opens Add Exercise. The live workout surfaces it as the "+" in the
    /// grouped trailing toolbar; manual logs still use it from the body.
    func suggestExercise() {
        Task { @MainActor in
            guard let request = await makeSuggestedExerciseRequestAsync() else {
                suggestExerciseFailed = true
                return
            }
            guard !Task.isCancelled else { return }
            suggestExerciseRequest = request
        }
    }

    /// Shared off-main request construction for the legacy Suggest sheet and
    /// the redesign's Add exercise sheet (BEST FIT / Another / More ideas).
    /// Never walks all history or the full exercise catalog on the main actor.
    func makeSuggestedExerciseRequestAsync() async -> SuggestedExerciseRequest? {
        await SuggestedExerciseRequestFactory.makeAsync(
            container: context.container,
            settings: settings,
            style: .personalized,
            existingExerciseNames: sessionExerciseNames,
            alreadyAllocatedByMuscle: activeAllocatedVolume(),
            excludingSessionID: session.id)
    }

    private var sessionExerciseNames: [String] {
        var names = session.plannedExerciseNames
        for exercise in session.exercisesInOrder where !names.contains(exercise.name) {
            names.append(exercise.name)
        }
        return names
    }

    /// Planned prescriptions are the allocation budget for a live workout. If
    /// an older/manual session has no prescriptions, its saved working sets are
    /// the best available budget instead.
    func activeAllocatedVolume() -> [String: Double] {
        let sets = LiveWorkoutVolumeCalculator.totals(
            LiveWorkoutVolumeCalculator.sets(from: session))
        guard !session.plannedPrescriptions.isEmpty else {
            return sets.reduce(into: [:]) { $0[$1.key.rawValue] = $1.value }
        }
        let planned = LiveWorkoutVolumeCalculator.plannedTotals(
            session.plannedPrescriptions, creditsByName: plannedCreditsByName())
        return planned.reduce(into: [:]) { $0[$1.key.rawValue] = $1.value }
    }

    func addSuggestedExercise(_ suggestion: SuggestedWorkoutExercise) {
        guard let exercise = exerciseForName(named: suggestion.name)
                ?? (try? WorkoutRepository.findOrCreateExercise(named: suggestion.name,
                                                                 in: context)) else { return }
        if !sessionExerciseNames.contains(where: {
            $0.caseInsensitiveCompare(exercise.name) == .orderedSame
        }) {
            session.plannedExerciseNames.append(exercise.name)
            // Record the suggestion's set/rep prescription so the exercise's Add
            // Set action honors it, without opening the set editor (field report:
            // "Suggest Exercise" must return to the workout screen).
            var prescriptions = session.plannedPrescriptions
            if !prescriptions.contains(where: {
                $0.exerciseName.caseInsensitiveCompare(exercise.name) == .orderedSame
            }) {
                // Follow the live workout's chosen Rep Scheme (e.g. 8-8-8 = 3
                // sets); only fall back to the suggestion's set count when no
                // scheme could be resolved.
                let scheme = WorkoutRepScheme.used(by: session)
                    ?? (session.plannedRepLadder.isEmpty ? nil : session.plannedRepLadder)
                let sets: [PlannedSetPrescription]
                if let scheme, WorkoutRepScheme.isValid(scheme) {
                    sets = scheme.map { PlannedSetPrescription(targetReps: $0,
                                                               targetWeightKg: nil) }
                } else {
                    sets = (0..<max(1, suggestion.plannedSets)).map { _ in
                        PlannedSetPrescription(targetReps: suggestion.repRange.lowerBound,
                                               targetWeightKg: nil)
                    }
                }
                prescriptions.append(PlannedExercisePrescription(exerciseName: exercise.name,
                                                                 sets: sets))
                // Never let the prescription setter replace the legacy name
                // projection: previous-workout and manually added exercises
                // without prescriptions must stay in the workout.
                session.setPlannedPrescriptionsPreservingExerciseNames(prescriptions)
            }
            try? context.save()
        }
        recordActivity()
    }

    func exerciseForName(named name: String) -> Exercise? {
        if let indexed = plannedExerciseIndex[name] { return indexed }
        if let exact = ExerciseCatalogSnapshot.exercise(named: name, in: context) {
            return exact
        }
        // Bounded single-row fallback; never pull the whole catalog on main.
        let canonical = ExerciseLibrary.template(matching: name)?.name ?? name
        if canonical != name,
           let canonicalMatch = ExerciseCatalogSnapshot.exercise(named: canonical, in: context) {
            return canonicalMatch
        }
        return nil
    }
}
