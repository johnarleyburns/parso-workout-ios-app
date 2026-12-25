import Foundation
import Testing
@testable import CadenceCore

struct RacePlanTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 2
        return calendar
    }
    private let now = Date(timeIntervalSince1970: 1_798_070_400) // 2026-12-24

    private func race(weeks: Int, plus days: Int = 0) -> Date {
        calendar.date(byAdding: .day, value: weeks * 7 + days, to: now)!
    }

    private func propose(_ goal: RaceGoal, weeks: Int, plus: Int = 0, days: Int = 4,
                         recent: RecentTraining = RecentTraining(longestRunMeters: 10_000, weeklyRunMeters: 25_000))
        throws -> RacePlanBuilder.Proposal {
        try RacePlanBuilder.build(.init(goal: goal, raceDate: race(weeks: weeks, plus: plus), days: days, longDay: 1),
                                  recent: recent, now: now, calendar: calendar)
    }

    @Test(arguments: RaceGoal.allCases, [3, 4, 5, 6])
    func noRunJumpsMoreThanTenPercentPastTheLastThirtyDays(goal: RaceGoal, days: Int) throws {
        for weeks in [5, 12, 20] {
            for plus in 0..<7 {
                let plan = try propose(goal, weeks: weeks, plus: plus, days: days).plan
                let runs = plan.sessions.filter { $0.type == .run && $0.kind != .race }
                for run in runs {
                    let before = runs.filter { $0.date < run.date && run.date.timeIntervalSince($0.date) <= 30 * 86_400 }
                    let longest = max(before.map(\.meters).max() ?? 0,
                                      run.date.timeIntervalSince(now) <= 30 * 86_400 ? 10_000 : 0)
                    #expect(run.meters <= longest * 1.1 + 500, "\(goal) \(weeks)+\(plus): \(run.meters) after \(longest)")
                }
            }
        }
    }

    @Test(arguments: RaceGoal.allCases)
    func theRaceIsLastWithTwoClearDaysBeforeIt(goal: RaceGoal) throws {
        for plus in 0..<7 {
            let plan = try propose(goal, weeks: 10, plus: plus, days: 6).plan
            let last = try #require(plan.sessions.max { $0.date < $1.date })
            #expect(last.kind == .race)
            #expect(calendar.isDate(last.date, inSameDayAs: race(weeks: 10, plus: plus)))
            #expect(plan.sessions.filter { $0.kind == .race }.count == 1)
            for session in plan.sessions where session.kind != .race {
                #expect(last.date.timeIntervalSince(session.date) > 2 * 86_400)
                #expect(session.date > now)
            }
        }
    }

    @Test func theTaperCutsDistanceAndKeepsTheHardRun() throws {
        let plan = try propose(.halfMarathon, weeks: 12, plus: 3).plan
        let peak = plan.weeks.map { $0.meters(of: .run) }.max() ?? 0
        let taper = try #require(plan.weeks.first { $0.phase == .taper })
        #expect(taper.meters(of: .run) <= peak * 0.65)
        #expect(taper.sessions.contains { $0.kind == .hard })
    }

    @Test func mostRunningIsEasy() throws {
        let plan = try propose(.marathon, weeks: 18, days: 5).plan
        for week in plan.weeks where week.phase == .build {
            let hard = week.sessions.filter { $0.kind == .hard }.reduce(0) { $0 + $1.meters }
            #expect(hard <= week.meters(of: .run) * 0.35)
        }
    }

    @Test func aTriathlonPlanTrainsAllThreeSports() throws {
        let plan = try propose(.sprintTriathlon, weeks: 10).plan
        let types = Set(plan.weeks[1].sessions.map(\.type))
        #expect(types == [.swim, .cycle, .run])
        #expect(plan.sessions.contains { $0.kind == .brick })
    }

    @Test func aShortRunwayIsSaidPlainly() throws {
        #expect(throws: RacePlanBuilder.Failure.tooSoon) { try propose(.fiveK, weeks: 1) }
        #expect(throws: RacePlanBuilder.Failure.tooFar) { try propose(.fiveK, weeks: 60) }
        let new = RecentTraining()
        #expect(try propose(.marathon, weeks: 6, recent: new).isShortOnTime)
        #expect(try !propose(.fiveK, weeks: 14, recent: new).isShortOnTime)
    }

    @Test func aGarminRunTicksOffThePlannedSession() throws {
        let plan = try propose(.tenK, weeks: 8).plan
        let session = try #require(plan.sessions.first { $0.kind == .easy })
        let run = DistanceEntry(type: .run, start: session.date.addingTimeInterval(30_000),
                                meters: session.meters * 0.9, movingSeconds: 1_800)
        let later = session.date.addingTimeInterval(3 * 86_400)
        #expect(RacePlanProgress.states(plan, entries: [run], now: later, calendar: calendar)[session.id] == .done)
        #expect(RacePlanProgress.states(plan, entries: [], now: later, calendar: calendar)[session.id] == .missed)
    }

    @Test func everyRuleHasAReadableSource() {
        for goal in RaceGoal.allCases {
            for id in RacePlan.citationIDs(for: goal) {
                #expect(CitationRegistry.citation(forId: id) != nil)
                #expect(CitationRegistry.usageReason(forId: id)?.isEmpty == false)
            }
        }
    }
}
