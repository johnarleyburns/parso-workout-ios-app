import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Observations are a Home surface again, under Yoga. The dashboard is
    /// already computed for this screen, so the compact bar and its sheet reuse
    /// its cited suggestions instead of starting a second coach pipeline.
    var homeObservationSuggestions: [HomeSuggestion] {
        guard coachSnapshotReady else { return [] }
        let dismissed = ProgressObservationFeed.dismissedKeys(
            raw: dismissedObservationKeysRaw)
        return dashboard.suggestions.filter {
            !dismissed.contains($0.sourceClaimKey)
        }
    }

    func clearAllHomeObservations() {
        var dismissed = ProgressObservationFeed.dismissedKeys(raw: dismissedObservationKeysRaw)
        dismissed.formUnion(homeObservationSuggestions.map(\.sourceClaimKey))
        dismissedObservationKeysRaw = dismissed.sorted().joined(separator: "|")
    }

    var dashboard: HomeDashboardState {
        if let cachedDashboard { return cachedDashboard }
        return makeDashboard()
    }

    func makeDashboard() -> HomeDashboardState {
        let snapshot = CoachSnapshot(
            facts: coachSnapshot.facts, coachFacts: coachSnapshot.coachFacts,
            insights: coachSnapshot.insights, recommendation: coachSnapshot.recommendation,
            decision: coachSnapshot.decision, plan: coachSnapshot.plan,
            behindPlan: coachSnapshot.behindPlan, addOn: coachSnapshot.addOn,
            readiness: coachSnapshot.readiness, optimizedPlan: coachSnapshot.optimizedPlan,
            engineObservation: coachSnapshot.engineObservation)
        return HomeDashboardPresenter.make(
            snapshot: snapshot,
            schedule: settings.coachSchedulePreferences,
            goal: settings.trainingGoal,
            experience: settings.experienceLevel,
            userAge: settings.userAge,
            liveVolumeDelta: liveVolumeDelta,
            weeklyCardio: weeklyIntent?.weeklyCardioSummary ?? cachedWeeklyCardio,
            weeklyYogaMinutes: weeklyIntent?.yogaMinutes,
            activityDose: cachedWeeklyActivityDose,
            restoredWeeklySetsByMuscle: weeklyIntent?.setsByMuscle)
    }
}
