import SwiftUI
import SwiftData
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

/// Lightweight identity for the settled Today recommendation projection. Every
/// field is already in memory or a scalar; no persistence traversal or payload
/// decode happens while SwiftUI decides whether to re-run the projection task.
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
    let yogaMinutes: Int
    let cardioTargetMinutes: Double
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

/// Content key for the expensive all-history weekly Coach projection. Weather
/// fetch-state transitions, dashboard rebuilds and other presentation-only
/// changes do not alter it, so they cannot re-run the background history walk.
struct HomeCoachHistoryComputeKey: Equatable {
    let historyToken: UUID
    let sessionCount: Int
    let cardioCount: Int
    let mindfulnessCount: Int
    let dayKey: String
    let timeBucket: String
    let timeZoneIdentifier: String
    let scheduledToday: [HomeScheduledCoachItem]
    let weather: WorkoutWeatherSnapshot?
    let weatherDisplayAvailable: Bool
    let recommendation: HomeRecommendation?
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
            sessionCount: homeHistorySnapshot.sessionCount,
            cardioCount: homeHistorySnapshot.cardioCount,
            mindfulnessCount: homeHistorySnapshot.mindfulnessCount,
            scheduled: scheduledWorkoutTaskSignatures,
            scheduledVisibleCount: scheduledWorkouts.reduce(0) { $0 + ($1.isVisible ? 1 : 0) },
            plannedTodayCount: cachedWorkoutsTodayRows.reduce(0) { partial, row in
                if case .planned = row.status { return partial + 1 }
                return partial
            },
            dashboardReady: dashboardActivityReady,
            restoreComplete: displayRestoreComplete,
            yogaMinutes: Int((weeklyIntent?.yogaMinutes ?? 0).rounded()),
            cardioTargetMinutes: cachedDashboard?.cardioDetail.targetMinutes ?? 150,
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

    /// Home knew of a scheduled workout today when it was last open, so its
    /// place is kept until the schedule has been read again.
    var awaitingTodaySchedule: Bool {
        !recommendationState.scheduleLoaded && HomeScheduleMarker.isScheduled(on: Date())
    }

    func refreshTodayScheduleCache() async {
        await Task.yield()
        guard !Task.isCancelled else { return }
        let projection = todayScheduleProjection(now: Date())
        guard !Task.isCancelled else { return }
        if cachedTodayScheduledItems != projection.items {
            cachedTodayScheduledItems = projection.items
        }
        if cachedTodaySkippedItems != projection.skipped {
            cachedTodaySkippedItems = projection.skipped
        }
        HomeScheduleMarker.record(!projection.items.isEmpty, on: Date())
        if !recommendationState.scheduleLoaded { recommendationState.scheduleLoaded = true }
    }

    func refreshTodayCoachProjectionCache() async {
        await Task.yield()
        guard !Task.isCancelled else { return }
        guard let container = cadenceModelContainer else {
            let projection = homeCoachTodayProjection()
            guard !Task.isCancelled else { return }
            if cachedCoachProjection != projection { cachedCoachProjection = projection }
            return
        }
        let now = Date()
        let calendar = MondayFirstCalendar.make()
        let items = todayScheduledItems(now: now, calendar: calendar)
        let scheduledLegacy = HomeTodaySchedulePresenter.coachItems(items)
        let weatherDisplay = HomeWeatherEligibility.display(
            snapshot: recommendationState.weather,
            cachedAt: homeCoachWeatherCachedAt,
            now: now,
            preferenceEnabled: settings.useWeatherForCoach,
            authorized: HomeWeatherProvider.shared.isWeatherAuthorized(),
            unit: settings.unit)
        let weather = weatherDisplay == nil ? nil : recommendationState.weather
        let recommendation = recommendationState.recommendation
        let hazardReason = weatherDisplay?.hazardReason
        let weatherAvailable = weatherDisplay != nil
        let historyKey = HomeCoachHistoryComputeKey(
            historyToken: historyRefreshToken,
            sessionCount: homeHistorySnapshot.sessionCount,
            cardioCount: homeHistorySnapshot.cardioCount,
            mindfulnessCount: homeHistorySnapshot.mindfulnessCount,
            dayKey: Self.dayString(now),
            timeBucket: WorkoutTimeOfDay(date: now, calendar: calendar).rawValue,
            timeZoneIdentifier: calendar.timeZone.identifier,
            scheduledToday: scheduledLegacy,
            weather: weather,
            weatherDisplayAvailable: weatherAvailable,
            recommendation: recommendation)
        let background: HomeCoachBackgroundHistory
        if cachedCoachHistoryKey == historyKey, let cachedHistory = cachedCoachHistoryBase {
            background = HomeCoachBackgroundHistory(
                history: cachedHistory,
                hasEligibleHistory: cachedCoachHasEligibleHistory)
        } else {
            background = await Task.detached(priority: .utility) { () -> HomeCoachBackgroundHistory in
                let bg = ModelContext(container)
                let bgSessions = (try? WorkoutRepository.allSessions(bg)) ?? []
                let bgCardio = (try? WorkoutRepository.allCardio(bg)) ?? []
                let bgMindful = (try? bg.fetch(FetchDescriptor<MindfulnessSession>())) ?? []
                let history = HomeWeeklyCoachHistory.make(
                    sessions: bgSessions, cardio: bgCardio, mindfulness: bgMindful,
                    now: now, weather: weather, recommendation: recommendation,
                    scheduledToday: scheduledLegacy, refreshContext: nil)
                let hasEligible = bgSessions.contains {
                    $0.deletedAt == nil && $0.countsAsStrengthHistory && $0.date <= now
                } || bgCardio.contains {
                    $0.deletedAt == nil && $0.end != nil && $0.start <= now
                } || bgMindful.contains {
                    $0.kind == .yoga && $0.endedAt != nil && $0.start <= now
                }
                return HomeCoachBackgroundHistory(history: history, hasEligibleHistory: hasEligible)
            }.value
            guard !Task.isCancelled else { return }
            cachedCoachHistoryKey = historyKey
            cachedCoachHistoryBase = background.history
            cachedCoachHasEligibleHistory = background.hasEligibleHistory
        }
        let history = homeCoachHistoryWithContext(
            base: background.history, scheduledItems: items,
            weatherDisplayAvailable: weatherAvailable, hazardReason: hazardReason,
            now: now, calendar: calendar)
        let presentation = makeHomeCoachPresentation(
            history: history, scheduledItems: items, now: now, calendar: calendar,
            hasEligibleHistoryOverride: background.hasEligibleHistory)
        let projection = HomeCoachTodayProjection(presentation: presentation, history: history)
        if cachedCoachProjection != projection {
            cachedCoachProjection = projection
        }
    }
}

private struct HomeCoachBackgroundHistory: Sendable {
    let history: HomeWeeklyCoachHistory
    let hasEligibleHistory: Bool
}
