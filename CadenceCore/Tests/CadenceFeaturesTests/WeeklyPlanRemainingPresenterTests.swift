import Foundation
import Testing
@testable import CadenceCore
import CadencePhoneFeatures

struct WeeklyPlanRemainingPresenterTests {
    private func date(_ day: Int) -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 6
        components.day = 22 + day // Monday 22 June 2026
        components.hour = 12
        return Calendar(identifier: .gregorian).date(from: components) ?? Date()
    }

    @Test func countsPlanSessionsFromTodayThroughSunday() {
        let now = date(1) // Tuesday
        let start = WeeklyStats.weekStart(now: now)
        let days = (0..<7).map { offset -> WeeklyPlan.DayOutline in
            let dayDate = Calendar.current.date(byAdding: .day, value: offset, to: start) ?? start
            let sessions: [PlannedSession]
            switch offset {
            case 0:
                sessions = [PlannedSession(id: "mon", kind: .strength, label: "Strength",
                                           isRest: false)]
            case 1:
                sessions = [PlannedSession(id: "tue-strength", kind: .strength, label: "Strength",
                                           isRest: false),
                            PlannedSession(id: "tue-cardio", kind: .moderateAerobic, label: "Cardio",
                                           isRest: false)]
            case 2:
                sessions = [PlannedSession(id: "wed", kind: .strength, label: "Strength",
                                           isRest: false)]
            case 6:
                sessions = [PlannedSession(id: "sun", kind: .rest, label: "Rest",
                                           isRest: true)]
            default:
                sessions = []
            }
            return WeeklyPlan.DayOutline(date: dayDate, label: "Day \(offset)",
                                         sessions: sessions,
                                         isToday: offset == 1,
                                         isCompleted: offset == 0,
                                         isFuture: offset > 1,
                                         isPast: offset < 1)
        }
        let plan = WeeklyPlan(days: days, generatedAt: now)

        #expect(WeeklyPlanRemainingPresenter.remainingSessions(in: plan, now: now) == 3)
    }

    @Test func completedAndRestDaysDoNotCount() {
        let now = date(1)
        let start = WeeklyStats.weekStart(now: now)
        let days = (0..<7).map { offset in
            let dayDate = Calendar.current.date(byAdding: .day, value: offset, to: start) ?? start
            return WeeklyPlan.DayOutline(
                date: dayDate, label: "Day \(offset)",
                sessions: [PlannedSession(id: "\(offset)", kind: .rest, label: "Rest",
                                          isRest: true)],
                isCompleted: offset >= 1)
        }
        let plan = WeeklyPlan(days: days, generatedAt: now)
        #expect(WeeklyPlanRemainingPresenter.remainingSessions(in: plan, now: now) == 0)
    }
}
