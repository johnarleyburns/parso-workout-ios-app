import Foundation
import CadenceCore

/// Counts the coach-plan sessions that are still ahead in the current
/// Monday–Sunday training week. "Sessions remaining" must come from the plan,
/// not from the smaller set of user-scheduled workout records.
public enum WeeklyPlanRemainingPresenter {
    public static func remainingSessions(in plan: WeeklyPlan,
                                         now: Date = Date()) -> Int {
        let today = Calendar.current.startOfDay(for: now)
        let weekStart = WeeklyStats.weekStart(now: now)
        guard let weekEnd = Calendar.current.date(byAdding: .day, value: 7, to: weekStart) else {
            return 0
        }
        return plan.days
            .filter { $0.date >= today && $0.date < weekEnd && !$0.isCompleted }
            .reduce(0) { total, day in
                total + day.sessions.filter { !$0.isRest }.count
            }
    }
}
