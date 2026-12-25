import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Loads distances and best times away from the main thread.
@MainActor @Observable
final class EnduranceHistoryModel {
    private(set) var history: EnduranceHistory?
    private(set) var failed = false
    @ObservationIgnored private var generation = 0

    func load(_ container: ModelContainer) async {
        generation += 1
        let mine = generation
        let gear = ActivityPreferences.shared.gear
        let result = await Task.detached(priority: .userInitiated) {
            try? EnduranceHistory.load(ModelContext(container), gear: gear)
        }.value
        guard mine == generation else { return }
        failed = result == nil
        guard let result else { return }
        history = result
        // Runs from a Garmin or any other watch finish their Calendar entries too.
        if let plan = ActivityPreferences.shared.racePlan {
            let changed = (try? RacePlanCalendar.markDone(plan, entries: result.entries, in: ModelContext(container))) ?? 0
            if changed > 0 { NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: nil) }
        }
    }
}

extension CardioType {
    /// The same symbol the start list uses.
    var enduranceSymbol: String { WorkoutType(cardioType: self)?.symbol ?? "figure.mixed.cardio" }
}
