import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// One exercise row in the live Routine details sheet. All counts sum the
/// partner sets together so a planned five-set lift reads as five total sets,
/// never ten.
public struct LiveRoutineDetailsRow: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let statusText: String
    public let doneText: String
    public let remainingText: String

    public init(id: UUID, name: String, statusText: String,
                doneText: String, remainingText: String) {
        self.id = id
        self.name = name
        self.statusText = statusText
        self.doneText = doneText
        self.remainingText = remainingText
    }
}

public enum LiveRoutineDetailsPresenter {
    public static func rows(contexts: [SessionRenderModel.ExerciseContext],
                            unit: MeasurementUnitPreference) -> [LiveRoutineDetailsRow] {
        contexts.map { context in
            let doneSets = context.sets.filter { !$0.isWarmup && $0.reps > 0 }
            let pendingSets = context.pendingSets.filter { $0.kind != .warmup }
            let pendingFallback = context.pendingReps.count
            let remaining = max(pendingSets.count, pendingFallback)
            let done = doneSets.count
            let status: String
            if remaining == 0, done > 0 {
                status = String(localized: "Done", bundle: FeatureLocalization.bundle)
            } else if done > 0 {
                status = String(localized: "In progress", bundle: FeatureLocalization.bundle)
            } else {
                status = String(localized: "Planned", bundle: FeatureLocalization.bundle)
            }
            let doneText = doneSets.isEmpty
                ? String(localized: "Nothing logged yet", bundle: FeatureLocalization.bundle)
                : doneSets.map {
                    "\(Format.weightValue($0.weight, unit: unit)) \(unit.abbreviation) × \($0.reps)"
                }.joined(separator: ", ")
            let remainingText = remaining == 0
                ? String(localized: "No sets left", bundle: FeatureLocalization.bundle)
                : String(localized: "\(remaining) sets left", bundle: FeatureLocalization.bundle)
            return LiveRoutineDetailsRow(
                id: context.exerciseID,
                name: context.name.localizedExerciseName,
                statusText: status,
                doneText: doneText,
                remainingText: remainingText)
        }
    }
}
