import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    /// Generates today's recommendation and refreshes weather only from
    /// bounded triggers. Fetched weather is never part of the task identity,
    /// so writing it back cannot cancel and restart this task in a cycle.
    func refreshHomeRecommendation() async {
        guard surface == .today else { return }
        // Stay on the fixed-height spinner until the activity projection has
        // settled. Generating on every intermediate startup key was what made
        // the card flash several different workouts.
        guard HomeRecommendationLoadingPolicy.canGenerate(
            activitySettled: dashboardActivityReady) else { return }
        let now = Date()
        let contextKey = homeRecommendationContextKey(now: now)
        if HomeRecommendationLoadingPolicy.shouldGenerate(
            current: recommendationState.recommendation,
            contextKey: recommendationState.contextKey,
            newContextKey: contextKey,
            activitySettled: dashboardActivityReady) {
            await generateHomeRecommendation(weather: recommendationState.weather, now: now,
                                             excludingCurrent: false)
            recommendationState.contextKey = contextKey
        }
        await refreshHomeWeather()
    }

    /// Best-effort, opt-in weather. A still-valid snapshot is reused without
    /// showing "Checking conditions" again or writing fresh state; only an
    /// expired/missing snapshot reaches WeatherKit.
    private func refreshHomeWeather() async {
        guard surface == .today else { return }
        guard settings.useWeatherForCoach else {
            clearHomeWeatherState()
            return
        }
        guard HomeWeatherProvider.shared.isWeatherAuthorized() else {
            clearHomeWeatherState()
            return
        }
        let now = Date()
        let currentIsValid = HomeWeatherEligibility.display(
            snapshot: recommendationState.weather,
            cachedAt: homeCoachWeatherCachedAt,
            now: now,
            preferenceEnabled: true,
            authorized: true,
            unit: settings.unit) != nil
        if currentIsValid {
            if homeCoachWeatherFetchState != .available {
                homeCoachWeatherFetchState = .available
            }
            return
        }
        let slot = Self.weatherRefreshSlot(for: now)
        let retryPending = homeWeatherHandledRetryToken != homeWeatherRetryToken
        if !retryPending, homeCoachWeatherFetchState == .unavailable,
           homeWeatherLastAttemptSlot == slot {
            return
        }
        homeWeatherLastAttemptSlot = slot
        homeWeatherHandledRetryToken = homeWeatherRetryToken
        if homeCoachWeatherFetchState != .checking {
            homeCoachWeatherFetchState = .checking
        }
        let weather = await HomeWeatherProvider.shared.currentWeather(
            preferenceEnabled: settings.useWeatherForCoach, now: Date())
        guard !Task.isCancelled,
              settings.useWeatherForCoach,
              HomeWeatherProvider.shared.isWeatherAuthorized() else { return }
        let nextState: HomeCoachWeatherFetchState = weather == nil ? .unavailable : .available
        if homeCoachWeatherFetchState != nextState {
            homeCoachWeatherFetchState = nextState
        }
        if recommendationState.weather != weather {
            recommendationState.weather = weather
        }
        let nextCachedAt: Date? = weather == nil ? nil : Date()
        if homeCoachWeatherCachedAt != nextCachedAt {
            homeCoachWeatherCachedAt = nextCachedAt
        }
        guard let weather else { return }
        // Retain the existing eligible selection unless it becomes unsuitable
        // or the athlete requested another. Never replace an open preview.
        if let current = recommendationState.recommendation,
           current.isOutdoor, weather.isOutdoorUnsafe {
            await generateHomeRecommendation(weather: weather, now: Date(),
                                             excludingCurrent: true)
            recommendationState.contextKey = homeRecommendationContextKey(now: Date())
        } else if recommendationState.recommendation == nil {
            await generateHomeRecommendation(weather: weather, now: Date(),
                                             excludingCurrent: false)
            recommendationState.contextKey = homeRecommendationContextKey(now: Date())
        }
    }

    /// Clears weather state without writing unchanged values, so disabling the
    /// preference cannot trigger a redundant UI invalidation chain.
    private func clearHomeWeatherState() {
        let hadState = homeCoachWeatherFetchState != .idle
            || recommendationState.weather != nil
            || homeCoachWeatherCachedAt != nil
        if homeCoachWeatherFetchState != .idle {
            homeCoachWeatherFetchState = .idle
        }
        if recommendationState.weather != nil {
            recommendationState.weather = nil
        }
        if homeCoachWeatherCachedAt != nil {
            homeCoachWeatherCachedAt = nil
        }
        if hadState {
            HomeWeatherProvider.shared.cancelOutstandingAndClearCache()
        }
    }

    /// Explicit Retry from the conditions row. Bumping the retry token changes
    /// the bounded task identity; no weather state is part of that identity.
    func retryHomeWeather() {
        homeWeatherRetryToken = UUID()
    }
}
