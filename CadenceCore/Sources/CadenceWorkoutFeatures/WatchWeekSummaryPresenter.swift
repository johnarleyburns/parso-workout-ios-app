import CadenceFeatures
import Foundation
import CadenceCore

/// The sole constructor of a phone-published `WatchSync.WeekSummary` from
/// `HomeDashboardState`. Every place that publishes the Watch's weekly
/// baseline (cold launch, coach refresh, activity/cardio refresh, and the
/// live volume-change path) must route through this projection so the
/// Watch never sees a different weekly total than iPhone This Week.
public enum WatchWeekSummaryPresenter {
    public static func make(
        dashboard: HomeDashboardState,
        setsPerMuscleGoal: Int = 12,
        cardioTargetMinutes: Double = 300,
        yogaMinutes: Double = 0,
        yogaTargetMinutes: Double = 150,
        updatedAt: Date = Date()
    ) -> WatchSync.WeekSummary {
        let goal = Double(max(1, setsPerMuscleGoal))
        let targetedRows = dashboard.volume.filter(\.isTracked)
        let setsTarget = targetedRows.reduce(0.0) { total, _ in total + goal }

        return WatchSync.WeekSummary(
            sets: dashboard.volume.reduce(0.0) { $0 + $1.sets },
            setsMinimum: setsTarget / WeeklySetProgress.maximum * WeeklySetProgress.minimum,
            setsTarget: setsTarget,
            cardioMinutes: dashboard.cardioDetail.moderateEquivalentMinutes,
            cardioTargetMinutes: max(1, cardioTargetMinutes),
            yogaMinutes: yogaMinutes,
            yogaTargetMinutes: max(1, yogaTargetMinutes),
            updatedAt: updatedAt,
            muscleSets: dashboard.volume.reduce(into: [:]) {
                $0[$1.group.rawValue] = $1.sets
            },
            muscleTargets: dashboard.volume.reduce(into: [:]) {
                $0[$1.group.rawValue] = $1.isTracked ? goal : 0
            }
        )
    }
}
