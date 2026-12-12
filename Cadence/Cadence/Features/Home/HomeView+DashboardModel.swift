import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// The durable Find workout, if one is waiting. Today surfaces it as a
    /// "continue building" row instead of silently keeping it hidden in Find.
    var currentPlanningDraft: PlanningDraft? {
        planningDrafts.first { $0.deletedAt == nil }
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
