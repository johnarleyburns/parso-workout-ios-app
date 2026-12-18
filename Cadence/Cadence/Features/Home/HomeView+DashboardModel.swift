import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Persists dismissal only for the observation keys the user just cleared.
    /// The bar owns its background-cached suggestion state so observation refreshes
    /// never invalidate the Home dashboard or recommendation cards.
    func clearAllHomeObservations(_ keys: [String]) {
        var dismissed = ProgressObservationFeed.dismissedKeys(raw: dismissedObservationKeysRaw)
        dismissed.formUnion(keys)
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
