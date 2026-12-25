import Foundation
import Testing
import CadenceCore
import CadenceFeatures
@testable import CadenceWorkoutFeatures
#if canImport(SwiftData)
import SwiftData
import CadencePhoneFeatures
#endif

@MainActor struct RunnerGoalsTests {
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "goals-\(UUID().uuidString)")! }

    @Test func goalsPlanAndGearSurviveARestart() throws {
        let store = defaults()
        let first = ActivityPreferences(defaults: store)
        first.setWeeklyGoal(40_000, for: .run)
        first.setWeeklyGoal(0, for: .swim)
        first.saveGear(GearItem(name: "Blue shoes", kind: .shoes, isDefault: true))
        let plan = try RacePlanBuilder.build(
            .init(goal: .tenK, raceDate: Date().addingTimeInterval(70 * 86_400), days: 4, longDay: 1),
            recent: RecentTraining()).plan
        first.racePlan = plan
        let again = ActivityPreferences(defaults: store)
        #expect(again.weeklyGoals == ["run": 40_000])
        #expect(again.racePlan?.id == plan.id)
        #expect(again.gear.first?.defaultSince != nil)
    }

    @Test func choicesSavedBeforeGoalsExistedStillLoad() {
        let store = defaults()
        store.set(Data(#"{"splitCues":false,"hiddenRouteMeters":400,"gear":[]}"#.utf8), forKey: ActivityPreferences.key)
        let loaded = ActivityPreferences(defaults: store)
        #expect(!loaded.splitCues)
        #expect(loaded.hiddenRouteMeters == 400)
        #expect(loaded.weeklyGoals.isEmpty)
    }

    @Test func onlyOnePairIsTheDefault() {
        let preferences = ActivityPreferences(defaults: defaults())
        preferences.saveGear(GearItem(name: "Old", kind: .shoes, isDefault: true))
        preferences.saveGear(GearItem(name: "New", kind: .shoes, isDefault: true))
        #expect(preferences.gear.filter(\.isDefault).map(\.name) == ["New"])
        #expect(preferences.gear.first?.defaultSince == nil)
    }

    @Test func aWeekCountsEveryRunFromAnySource() {
        let now = Date()
        let run = DistanceEntry(type: .run, start: now, meters: 12_000, movingSeconds: 3_600)
        let progress = WeeklyDistanceProgress.all(goals: ["run": 10_000, "cycle": 50_000], entries: [run], now: now)
        #expect(progress.map(\.type) == [.cycle, .run])
        #expect(progress.last?.isReached == true)
        #expect(progress.first?.remaining == 50_000)
    }

    @Test func calendarNamesUseTheRunnersUnit() {
        let session = RacePlanSession(id: UUID(), date: Date(), kind: .long, type: .run, meters: 16_000, minutes: 100)
        #expect(RacePlanPresentation.calendarTitle(session, goal: .marathon, unit: .kilometers) == "Long run, 16.0 km")
        #expect(RacePlanPresentation.calendarTitle(session, goal: .marathon, unit: .miles) == "Long run, 9.9 mi")
    }

#if canImport(SwiftData)
    @Test func aReviewedPlanFillsTheCalendarAndAGarminRunCompletesIt() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        let proposal = try RacePlanBuilder.build(
            .init(goal: .tenK, raceDate: Date().addingTimeInterval(60 * 86_400), days: 3, longDay: 1),
            recent: RecentTraining())
        let plan = try RacePlanCalendar.add(proposal.plan, startingAt: 420, unit: .kilometers, in: context)
        let rows = try ScheduledWorkoutStore.active(in: context)
        #expect(rows.count == plan.sessions.count)
        #expect(plan.sessions.allSatisfy { $0.scheduledID != nil })

        let first = try #require(plan.sessions.first)
        let run = DistanceEntry(type: .run, start: first.date.addingTimeInterval(30_000), meters: first.meters, movingSeconds: 1_500)
        #expect(try RacePlanCalendar.markDone(plan, entries: [run], in: context, now: first.date.addingTimeInterval(80_000)) == 1)
        #expect(try RacePlanCalendar.removeUpcoming(plan, in: context) == plan.sessions.count - 1)
    }

    @Test func defaultShoesGoOnNewRunsButNeverOverAChoice() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        let since = Date().addingTimeInterval(-86_400)
        let shoes = GearItem(name: "Blue", kind: .shoes, isDefault: true, defaultSince: since)
        func run(_ start: Date, chosen: Bool = false) -> CardioWorkout {
            let row = CardioWorkout(type: .run, start: start, end: start.addingTimeInterval(1_800), distance: 5_000)
            if chosen { row.activityDetail.gearChosen = true }
            context.insert(row)
            return row
        }
        let old = run(since.addingTimeInterval(-3_600)), new = run(since.addingTimeInterval(3_600))
        let none = run(since.addingTimeInterval(9_000), chosen: true)
        try context.save()
        let history = try EnduranceHistory.load(context, gear: [shoes])
        #expect(history.entries.count == 3)
        #expect(old.activityDetail.gearID == nil)
        #expect(new.activityDetail.gearID == shoes.id)
        #expect(none.activityDetail.gearID == nil)
        #expect(DistanceTotals.meters(on: shoes, in: history.entries) == 5_000)
    }
#endif
}
