#if canImport(SwiftData)
import CadenceCore
import CadenceWorkoutFeatures
import Foundation
import SwiftData

/// The strength workout for Home's recommendation. It comes from the planner
/// behind Coach's Pick on the Watch, so both show the same workout.
public enum HomeCoachPlan {
    /// Runs on the caller's background thread. `skipping` leaves out exercises, for
    /// "Another". Nil before there is enough history to plan from.
    public static func make(container: ModelContainer?, settings: TodaySuggestionSettingsSnapshot,
                            activeSessionID: UUID?, skipping names: Set<String> = [],
                            now: Date = Date()) -> WorkoutPlan? {
        guard let container,
              let snapshot = try? TodaySuggestionLaunchBuilder.load(
                in: ModelContext(container), activeSessionID: activeSessionID, settings: settings),
              let request = snapshot.request else { return nil }
        return plan(for: request, skipping: names, now: now)
    }

    public static func plan(for request: CoachSuggestionRequest, skipping names: Set<String> = [],
                            now: Date = Date()) -> WorkoutPlan? {
        let wanted = names.isEmpty ? request : CoachSuggestionRequest(
            input: request.input.excludingCandidates(named: names), unit: request.unit,
            warmupMinutes: request.warmupMinutes, cooldownMinutes: request.cooldownMinutes)
        return CoachSuggestionService.generate(
            from: CoachSuggestionSnapshotBuilder.make(request: wanted, generatedAt: now))?.plan
    }
}
#endif
