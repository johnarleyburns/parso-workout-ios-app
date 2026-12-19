import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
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
        // Weather is best-effort, opt-in only, and arrives after the first card
        // render so location/WeatherKit never delays Home.
        guard settings.useWeatherForCoach else {
            homeCoachWeatherFetchState = .idle
            if recommendationState.weather != nil || homeCoachWeatherCachedAt != nil {
                recommendationState.weather = nil
                homeCoachWeatherCachedAt = nil
                HomeWeatherProvider.shared.cancelOutstandingAndClearCache()
            }
            return
        }
        guard HomeWeatherProvider.shared.isWeatherAuthorized() else {
            homeCoachWeatherFetchState = .idle
            recommendationState.weather = nil
            homeCoachWeatherCachedAt = nil
            HomeWeatherProvider.shared.cancelOutstandingAndClearCache()
            return
        }
        let requestToken = recommendationGenerationToken
        let revision = homeCoachPresentation.revision
        homeCoachWeatherFetchState = .checking
        let weather = await HomeWeatherProvider.shared.currentWeather(
            preferenceEnabled: settings.useWeatherForCoach, now: Date())
        guard !Task.isCancelled,
              recommendationGenerationToken == requestToken,
              settings.useWeatherForCoach,
              HomeWeatherProvider.shared.isWeatherAuthorized(),
              homeCoachPresentation.revision == revision
                || recommendationState.recommendation == nil else { return }
        homeCoachWeatherFetchState = weather == nil ? .unavailable : .available
        if let weather {
            recommendationState.weather = weather
            homeCoachWeatherCachedAt = Date()
        } else {
            recommendationState.weather = nil
            homeCoachWeatherCachedAt = nil
        }
        // Retain the existing eligible selection unless it becomes unsuitable
        // or the athlete requested another. Never replace an open preview.
        if let current = recommendationState.recommendation,
           current.isOutdoor, let weather, weather.isOutdoorUnsafe {
            await generateHomeRecommendation(weather: weather, now: Date(),
                                             excludingCurrent: true)
        } else if recommendationState.recommendation == nil {
            await generateHomeRecommendation(weather: weather, now: Date(),
                                             excludingCurrent: false)
        }
    }

}
