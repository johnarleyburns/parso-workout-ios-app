import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension CustomRoutineEditorView {
    private struct SuggestItemSnapshot: Sendable {
        let movement: String
        let sets: Int
        let reps: Int
    }

    /// Builds the suggestion request from a background catalog/history read so
    /// opening the routine editor never scans SwiftData on the main actor.
    @MainActor
    func suggestExercise() {
        let container = context.container
        let trainingGoal = settings.trainingGoal
        let experienceLevel = settings.experienceLevel
        let schedule = settings.coachSchedulePreferences
        let preferredWorkoutStyle = settings.preferredWorkoutStyle
        let allowedEquipmentIDs = settings.allowedEquipmentIDs
        let draft = items.map {
            SuggestItemSnapshot(movement: $0.movement, sets: $0.sets, reps: $0.reps)
        }
        Task { @MainActor in
            let request = await Task.detached(priority: .userInitiated) { () -> SuggestedExerciseRequest? in
                let background = ModelContext(container)
                do {
                    let all = try WorkoutRepository.allExercises(background)
                    let credits = Dictionary(
                        all.map { ($0.name.lowercased(), $0.volumeCredits) },
                        uniquingKeysWith: { first, _ in first })
                    let prescriptions = draft.map { item in
                        PlannedExercisePrescription(
                            exerciseName: item.movement,
                            sets: (0..<max(1, item.sets)).map { _ in
                                PlannedSetPrescription(targetReps: item.reps)
                            })
                    }
                    let allocated = LiveWorkoutVolumeCalculator.plannedTotals(
                        prescriptions, creditsByName: credits)
                        .reduce(into: [String: Double]()) { $0[$1.key.rawValue] = $1.value }
                    return try SuggestedExerciseRequestFactory.make(
                        context: background,
                        trainingGoal: trainingGoal,
                        experienceLevel: experienceLevel,
                        schedule: schedule,
                        preferredWorkoutStyle: preferredWorkoutStyle,
                        allowedEquipmentIDs: allowedEquipmentIDs,
                        style: .personalized,
                        existingExerciseNames: draft.map(\.movement),
                        alreadyAllocatedByMuscle: allocated)
                } catch {
                    return nil
                }
            }.value
            guard !Task.isCancelled else { return }
            if let request {
                suggestExerciseRequest = request
            } else {
                suggestExerciseFailed = true
            }
        }
    }
}
