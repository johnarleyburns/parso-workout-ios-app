import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension SessionView {
    /// Live strength Coach says context. Values only, bucketed by logged set
    /// and elapsed minutes so a fast set-entry loop cannot spam generation.
    var activeStrengthCoachSaysContext: CoachSaysContext {
        let workingSets = session.orderedSets.filter { !$0.isWarmup }
        let names = session.exercisesInOrder.map(\.name)
        var lastSetText: String?
        if let last = workingSets.last {
            let name = last.exercise?.name ?? ""
            let load = last.usesBodyweight
                ? String(localized: "Bodyweight")
                : Format.weight(last.weight, unit: settings.unit)
            lastSetText = "\(name) \(load) × \(last.reps) reps"
        }
        let elapsed = active.clock.elapsed()
        let title = session.title.isEmpty ? String(localized: "Workout") : session.title
        return CoachSaysContexts.strength(
            title: title,
            elapsed: elapsed,
            workingSets: workingSets.count,
            exerciseCount: names.count,
            lastSet: lastSetText,
            refreshKey: "\(workingSets.count)-\(names.count)-\(Int(elapsed / 60))")
    }
}
