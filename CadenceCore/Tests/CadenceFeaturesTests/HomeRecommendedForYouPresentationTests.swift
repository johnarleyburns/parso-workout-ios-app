import Foundation
import Testing
import CadencePhoneFeatures

/// Production wiring locks for the Recommended for You / WeatherKit / time-aware
/// Coach says batch. Rendered behavior is covered on device; these tests keep
/// the requested surfaces and guards in place.
struct HomeRecommendedForYouPresentationTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func exists(_ relativePath: String) -> Bool {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return FileManager.default.fileExists(
            atPath: root.appendingPathComponent(relativePath).path)
    }

    @Test func observationsCountCircleIsRemoved() throws {
        let observations = try source("Cadence/Cadence/Features/Shared/ObservationsSection.swift")
        #expect(!observations.contains("MuscleFocusThumbnail"))
        #expect(!observations.contains("observationsCount"))
        #expect(!observations.contains("suggestions.count"))
        #expect(!observations.contains("illustration"))
        #expect(!observations.contains(".overlay(alignment: .topTrailing)"))
        #expect(!exists("Cadence/Cadence/Features/Home/MuscleFocusThumbnail.swift"))
        let ratchet = try source("scripts/check-accessibility-ratchet.sh")
        #expect(!ratchet.contains("MuscleFocusThumbnail.swift"))
        let reflow = try source("CadenceCore/Tests/CadenceFeaturesTests/LiveWorkoutReflowGuardTests.swift")
        #expect(!reflow.contains("MuscleFocusThumbnail.swift"))
    }

    @Test func recommendedForYouSitsBetweenCoachSaysAndStartAWorkout() throws {
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        let coach = try #require(scroll.range(of: "dashboardTopContent"))
        let card = try #require(scroll.range(of: "homeTodayScheduleOrRecommendationContent"))
        let start = try #require(scroll.range(of: "workoutStartControls"))
        #expect(coach.lowerBound < card.lowerBound)
        #expect(card.lowerBound < start.lowerBound)
        #expect(content.contains("coachSaysPanel"))
        #expect(content.contains("homeWeeklyCoachHistory"))
        let cardView = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        #expect(cardView.contains("Recommended for You"))
        #expect(cardView.contains("home.recommendedForYou"))
        #expect(cardView.contains("home.recommendedForYou.start"))
        #expect(cardView.contains("home.recommendedForYou.another"))
        #expect(cardView.contains("home.recommendedForYou.exercises"))
        #expect(cardView.contains("routine.exerciseSummary"))
        let actions = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(actions.contains("homeRecommendedForYouCard"))
        #expect(actions.contains("case .strength(let routine)"))
        #expect(actions.contains("EditablePlan.from("))
        #expect(actions.contains("plan: routine.plan"))
        #expect(actions.contains("launchSuggestedCardio(suggestion)"))
        #expect(actions.contains("startOutdoorWithGoal(type)"))
        #expect(actions.contains("HomeRecommendationHistoryStore"))
    }

    @Test func scheduledTodayReplacesRecommendedForYouAndShowsScheduleCard() throws {
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("HomeTodaySchedulePresenter.featured"))
        #expect(recommendation.contains("HomeTodayScheduleCard"))
        #expect(recommendation.contains("homeRecommendAnotherWorkoutCard"))
        #expect(recommendation.contains("rescheduleTarget"))
        #expect(recommendation.contains("scheduledToday:"))

        let scheduleCard = try source("Cadence/Cadence/Features/Home/HomeTodayScheduleCard.swift")
        #expect(scheduleCard.contains("Your Schedule Today"))
        #expect(scheduleCard.contains("home.scheduleToday.time"))
        #expect(scheduleCard.contains("home.scheduleToday.start"))
        #expect(scheduleCard.contains("home.scheduleToday.reschedule"))
        #expect(scheduleCard.contains("Reschedule"))
        #expect(scheduleCard.contains("LayoutMetrics.recommendedCardHeight"))
        #expect(scheduleCard.contains("Text(item.title)"))

        let another = try source("Cadence/Cadence/Features/Home/HomeRecommendAnotherWorkoutCard.swift")
        #expect(another.contains("Recommend another workout"))
        #expect(another.contains("home.recommendAnotherWorkout"))
        #expect(another.contains("Opens the recommendation details"))
        #expect(another.contains("HomeRecommendationDetailSheet"))
        #expect(!another.contains("home.recommendAnotherWorkout.start"))
        #expect(!another.contains("home.recommendAnotherWorkout.another"))

        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(lifecycle.contains("OccurrenceRescheduleView"))
        #expect(lifecycle.contains("rescheduleTarget"))
        #expect(lifecycle.contains("scheduledYogaLaunch"))

        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("HomeTodaySchedulePresenter.coachItems"))
        #expect(content.contains("scheduledToday: scheduled"))
    }

    @Test func weatherKitAndEntitlementsAreWired() throws {
        let provider = try source("Cadence/Cadence/Services/HomeWeatherProvider.swift")
        #expect(provider.contains("import WeatherKit"))
        #expect(provider.contains("import CoreLocation"))
        #expect(provider.contains("WeatherService.shared.weather(for:"))
        #expect(provider.contains("CLLocationManager"))
        #expect(provider.contains("requestWhenInUseAuthorization"))
        #expect(provider.contains("WeatherCondition"))
        for path in [
            "Cadence/Cadence/Cadence.Debug.entitlements",
            "Cadence/Cadence/Cadence.Release.entitlements",
            "Cadence/Cadence/Cadence.entitlements",
            "Cadence/Cadence Watch App Watch App/Cadence Watch App Watch App.entitlements",
        ] {
            let entitlements = try source(path)
            #expect(entitlements.contains("com.apple.developer.weatherkit"), "\(path)")
        }
        let info = try source("Cadence/Cadence/Info.plist")
        #expect(info.contains("local weather"))
        let about = try source("Cadence/Cadence/Features/Settings/AboutView.swift")
        #expect(about.contains("local weather"))
    }

    @Test func homeLifecycleComputesWeatherAwareRecommendationAndFeedsCoachSays() throws {
        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(scroll.contains("homeRecommendationRefreshKey"))
        #expect(scroll.contains("refreshHomeRecommendation()"))
        #expect(!lifecycle.contains("homeRecommendationRefreshKey"))
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("HomeWeatherProvider.shared.currentWeather()"))
        #expect(recommendation.contains("current.isOutdoor"))
        #expect(recommendation.contains("weather.isOutdoorUnsafe"))
        #expect(recommendation.contains("HomeRecommendationInput.make("))
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("weather: recommendationState.weather"))
        #expect(content.contains("recommendation: recommendationState.recommendation"))
        #expect(recommendation.contains("scheduledToday: HomeTodaySchedulePresenter.recommendationContexts"))
    }

    @Test func coachSaysContextUsesMomentFacts() throws {
        let contexts = try source("Cadence/Cadence/Features/Shared/CoachSaysContexts.swift")
        #expect(contexts.contains("history.coachFacts"))
        let history = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(history.contains("HomeWeeklyCoachHistory.make("))
        let prompt = try source("CadenceCore/Sources/CadenceCore/CoachSays.swift")
        #expect(prompt.contains("local weather"))
        #expect(prompt.contains("cool crisp morning jog"))
        #expect(prompt.contains("Avoid repeating"))
        #expect(prompt.contains("varied wording"))
    }
}
