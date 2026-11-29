import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Expansion and history for planned-only exercise rows (movements with no
/// logged sets yet, including rows created by "Use Previous Workout").
extension SessionView {
    func plannedPlanText(for name: String) -> String? {
        SessionViewModel.plannedSetsLine(session: session, exerciseName: name, unit: settings.unit)
    }

    func plannedLastTimeText(for name: String) -> String? {
        guard let exercise = plannedExerciseIndex[name]
                ?? (try? WorkoutRepository.findOrCreateExercise(named: name, in: context)) else {
            return nil
        }
        let sets = WorkoutRepository.lastTimeSets(for: exercise, excluding: session)
        guard !sets.isEmpty else { return nil }
        return sets.map {
            SessionRenderModel.setLineText(
                SessionRenderModel.SetDisplay(
                    setID: $0.id, weight: $0.weight, reps: $0.reps,
                    rpe: $0.rpe, isWarmup: $0.isWarmup,
                    usesBodyweight: $0.usesBodyweight,
                    isOwnerSet: $0.isOwnerSet,
                    performedBy: nil, isAllTimePR: false),
                unit: settings.unit)
        }.joined(separator: "  ·  ")
    }

    func togglePlannedExpansion(_ name: String) {
        withAnimation(.snappy(duration: 0.2)) {
            if expandedPlannedNames.contains(name) {
                expandedPlannedNames.remove(name)
            } else {
                expandedPlannedNames.insert(name)
            }
        }
        Haptics.selection()
    }

}
