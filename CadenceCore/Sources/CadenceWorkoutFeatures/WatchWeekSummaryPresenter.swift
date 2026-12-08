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
        updatedAt: Date = Date()
    ) -> WatchSync.WeekSummary {
        let targetedRows = dashboard.volume.filter {
            $0.isTracked && $0.group.isTargetedByDefault
        }
        let setsTarget = targetedRows.reduce(0.0) { total, _ in total + 12 }

        return WatchSync.WeekSummary(
            sets: dashboard.volume.reduce(0.0) { $0 + $1.sets },
            setsMinimum: setsTarget / WeeklySetProgress.maximum * WeeklySetProgress.minimum,
            setsTarget: setsTarget,
            cardioMinutes: dashboard.cardioDetail.moderateEquivalentMinutes,
            updatedAt: updatedAt,
            muscleSets: dashboard.volume.reduce(into: [:]) {
                $0[$1.group.rawValue] = $1.sets
            },
            muscleTargets: dashboard.volume.reduce(into: [:]) {
                let isTargeted = $1.isTracked && $1.group.isTargetedByDefault
                $0[$1.group.rawValue] = isTargeted ? 12 : 0
            }
        )
    }
}
