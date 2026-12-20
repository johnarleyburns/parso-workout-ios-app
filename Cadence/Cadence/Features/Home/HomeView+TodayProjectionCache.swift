import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Lightweight identity for recomputing today's scheduled occurrences without
/// decoding schedule payloads inside a SwiftUI body evaluation.
struct HomeTodayScheduleRefreshKey: Equatable {
    let dayKey: String
    let hour: Int
    let scheduled: [ScheduledWorkoutTaskSignature]
}

/// Lightweight identity for the settled Coach Says projection. Every field is
/// already in memory or a scalar; no persistence traversal or payload decode
/// happens while SwiftUI decides whether to re-run the projection task.
struct HomeCoachProjectionRefreshKey: Equatable {
    let dayKey: String
    let timeBucket: String
    let historyToken: UUID
    let sessionCount: Int
    let cardioCount: Int
    let mindfulnessCount: Int
    let scheduled: [ScheduledWorkoutTaskSignature]
    let scheduledVisibleCount: Int
    let plannedTodayCount: Int
    let dashboardReady: Bool
    let restoreComplete: Bool
    let weeklyIntent: HomeWeeklyIntentSnapshot?
    let dashboard: HomeDashboardState?
    let recommendation: HomeRecommendation?
    let weather: WorkoutWeatherSnapshot?
    let weatherCachedAt: Date?
    let weatherFetchState: HomeCoachWeatherFetchState
    let weatherPreferenceEnabled: Bool
    let weatherAuthorized: Bool
    let unit: MeasurementUnitPreference
    let excludedCardioTypes: [CardioType]
    let activeSession: HomeCoachActiveSession?
    let justSavedDayKey: String?
    let justSavedWorkoutID: UUID?
    let yogaTargetMinutes: Int
}

extension HomeView {
    var homeTodayScheduleRefreshKey: HomeTodayScheduleRefreshKey {
        let now = Date()
        return HomeTodayScheduleRefreshKey(
            dayKey: Self.dayString(now),
            hour: Calendar.current.component(.hour, from: now),
            scheduled: scheduledWorkoutTaskSignatures)
    }

    var homeCoachProjectionRefreshKey: HomeCoachProjectionRefreshKey {
        let now = Date()
        return HomeCoachProjectionRefreshKey(
            dayKey: Self.dayString(now),
            timeBucket: WorkoutTimeOfDay(date: now).rawValue,
            historyToken: historyRefreshToken,
            sessionCount: sessions.count,
            cardioCount: cardio.count,
            mindfulnessCount: mindfulnessSessions.count,
            scheduled: scheduledWorkoutTaskSignatures,
            scheduledVisibleCount: scheduledWorkouts.reduce(0) { $0 + ($1.isVisible ? 1 : 0) },
            plannedTodayCount: cachedWorkoutsTodayRows.reduce(0) { partial, row in
                if case .planned = row.status { return partial + 1 }
                return partial
            },
            dashboardReady: dashboardActivityReady,
            restoreComplete: displayRestoreComplete,
            weeklyIntent: weeklyIntent,
            dashboard: cachedDashboard,
            recommendation: recommendationState.recommendation,
            weather: recommendationState.weather,
            weatherCachedAt: homeCoachWeatherCachedAt,
            weatherFetchState: homeCoachWeatherFetchState,
            weatherPreferenceEnabled: settings.useWeatherForCoach,
            weatherAuthorized: HomeWeatherProvider.shared.isWeatherAuthorized(),
            unit: settings.unit,
            excludedCardioTypes: settings.excludedCardioTypes.sorted { $0.rawValue < $1.rawValue },
            activeSession: homeCoachActiveSession,
            justSavedDayKey: homeJustSavedDayKey,
            justSavedWorkoutID: homeJustSavedWorkoutID,
            yogaTargetMinutes: settings.coachSchedulePreferences.weeklyYogaGoalMinutes)
    }

    /// Body reads only this settled value. Until the first projection task
    /// lands, render the same fixed loading presentation instead of walking
    /// history or decoding schedule payloads on the render path.
    var displayedCoachProjection: HomeCoachTodayProjection {
        cachedCoachProjection ?? placeholderCoachProjection()
    }

    private func placeholderCoachProjection() -> HomeCoachTodayProjection {
        let now = Date()
        let calendar = MondayFirstCalendar.make()
        let history = HomeWeeklyCoachHistory(
            thisWeek: HomeWeeklyCoachHistory.Week(),
            lastWeek: HomeWeeklyCoachHistory.Week(),
            weekKey: "")
        let presentation = HomeCoachPresentation.make(input: HomeCoachPresentationInput(
            now: now,
            calendar: calendar,
            isHydrating: true,
            activeSession: homeCoachActiveSession,
            scheduledItems: [],
            indoorAlternative: nil,
            justSavedWorkoutID: nil,
            hasEligibleCompletedHistory: false,
            hasEligiblePlan: false,
            weeklyHistory: history,
            recommendation: nil,
            weather: nil,
            weatherCachedAt: nil,
            weatherPreferenceEnabled: settings.useWeatherForCoach,
            weatherAuthorized: HomeWeatherProvider.shared.isWeatherAuthorized(),
            unit: settings.unit,
            historyRevision: historyRefreshToken.uuidString,
            sessionStateKey: "none",
            selectedPlanID: nil,
            excludedKeys: settings.excludedCardioTypes.map(\.rawValue),
            weatherStatus: .hidden))
        return HomeCoachTodayProjection(presentation: presentation, history: history)
    }

    func refreshTodayScheduleCache() async {
        await Task.yield()
        guard !Task.isCancelled else { return }
        let items = todayScheduledItems(now: Date())
        guard !Task.isCancelled else { return }
        if cachedTodayScheduledItems != items {
            cachedTodayScheduledItems = items
        }
    }

    func refreshTodayCoachProjectionCache() async {
        await Task.yield()
        guard !Task.isCancelled else { return }
        let projection = homeCoachTodayProjection()
        guard !Task.isCancelled else { return }
        if cachedCoachProjection != projection {
            cachedCoachProjection = projection
        }
    }
}
