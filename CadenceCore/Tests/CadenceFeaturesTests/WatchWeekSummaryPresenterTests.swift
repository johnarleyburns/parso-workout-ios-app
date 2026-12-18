import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Regression for the reported defect: a successful WatchConnectivity handshake
/// rendered "0 sets / 0 min" on the Watch although iPhone This Week showed 111
/// sets and 76 cardio minutes. `WatchWeekSummaryPresenter` is the sole
/// constructor of the published `WatchSync.WeekSummary`, so this pins its exact
/// numeric mapping independent of when/why a publish is triggered.
struct WatchWeekSummaryPresenterTests {
    private func row(_ sets: Double, isTracked: Bool,
                     group: MuscleGroup = .chest) -> HomeDashboardState.VolumeRow {
        .init(group: group, displayName: group.displayName, scientificName: "Stub",
              sets: sets, zone: .productive, rangeText: "", normalized: 0,
              isTracked: isTracked, citationID: "stub")
    }

    private func dashboard(rows: [HomeDashboardState.VolumeRow], cardioMinutes: Double) -> HomeDashboardState {
        let progress = HomeDashboardState.Progress(completed: 0, target: 0, displayText: "", normalized: 0)
        let cardioDetail = HomeDashboardState.CardioDetail(
            loggedMinutes: cardioMinutes, easyMinutes: 0, moderateMinutes: cardioMinutes,
            vigorousMinutes: 0, moderateEquivalentMinutes: cardioMinutes, targetMinutes: 300,
            citationID: "stub")
        return HomeDashboardState(
            profileContext: .init(goal: "", experience: "", ageText: ""),
            strength: progress, cardio: progress, volumeCoverage: progress,
            volume: rows, cardioDetail: cardioDetail, activityDose: nil, suggestions: [])
    }

    @Test func exactSetsAndCardioMinutesMapThrough() {
        // Three tracked muscle rows totalling 111 sets, 76 cardio minutes.
        let state = dashboard(
            rows: [row(50, isTracked: true), row(40, isTracked: true), row(21, isTracked: true)],
            cardioMinutes: 76)

        let summary = WatchWeekSummaryPresenter.make(dashboard: state, updatedAt: Date(timeIntervalSince1970: 1_700_000_000))

        #expect(summary.sets == 111)
        #expect(summary.cardioMinutes == 76)
        #expect(summary.updatedAt == Date(timeIntervalSince1970: 1_700_000_000))
    }

    @Test func setsTargetAndMinimumUseOnlyTrackedRowsButTotalSetsIncludeEveryRow() {
        // Two tracked rows (target 24) plus one untracked row that still
        // contributes to the total-sets sum (existing all-row semantics).
        let state = dashboard(
            rows: [row(10, isTracked: true), row(10, isTracked: true), row(5, isTracked: false)],
            cardioMinutes: 0)

        let summary = WatchWeekSummaryPresenter.make(dashboard: state)

        #expect(summary.sets == 25)
        #expect(summary.setsTarget == 24)
        #expect(summary.setsMinimum == 24 / WeeklySetProgress.maximum * WeeklySetProgress.minimum)
    }

    @Test func updatedAtPassesThroughWithoutAlteringTotals() {
        let state = dashboard(rows: [row(12, isTracked: true)], cardioMinutes: 30)
        let stamp = Date(timeIntervalSince1970: 42)

        let summary = WatchWeekSummaryPresenter.make(dashboard: state, updatedAt: stamp)

        #expect(summary.updatedAt == stamp)
        #expect(summary.sets == 12)
        #expect(summary.cardioMinutes == 30)
    }

    @Test func muscleSetsAndTargetsTravelWithTheSummary() {
        let state = dashboard(rows: [row(7, isTracked: true, group: .chest),
                                     row(3, isTracked: false, group: .biceps)],
                              cardioMinutes: 12)
        let summary = WatchWeekSummaryPresenter.make(dashboard: state)
        #expect(summary.muscleSets["chest"] == 7)
        #expect(summary.muscleSets["biceps"] == 3)
        #expect(summary.muscleTargets["chest"] == 12)
        #expect(summary.muscleTargets["biceps"] == 0)

        let restored = WatchSync.WeekSummary.from(context: WatchSync.WeekSummary.contextDict(summary))
        #expect(restored?.muscleSets == summary.muscleSets)
        #expect(restored?.muscleTargets == summary.muscleTargets)
    }

    @Test func customCardioGoalTravelsWithTheSummaryAndContext() {
        let state = dashboard(rows: [row(10, isTracked: true)], cardioMinutes: 120)
        let summary = WatchWeekSummaryPresenter.make(
            dashboard: state, setsPerMuscleGoal: 10, cardioTargetMinutes: 420)
        #expect(summary.cardioTargetMinutes == 420)
        #expect(summary.muscleTargets["chest"] == 10)
        let restored = WatchSync.WeekSummary.from(context: WatchSync.WeekSummary.contextDict(summary))
        #expect(restored?.cardioTargetMinutes == 420)
    }
}
