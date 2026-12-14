import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Value state for Home's recommendation card. Kept in one @State property so
/// HomeView.swift stays under the view LOC budget.
struct HomeRecommendationViewState: Equatable {
    var recommendation: HomeRecommendation?
    var weather: WorkoutWeatherSnapshot?
    var contextKey: String?

    init(recommendation: HomeRecommendation? = nil,
         weather: WorkoutWeatherSnapshot? = nil,
         contextKey: String? = nil) {
        self.recommendation = recommendation
        self.weather = weather
        self.contextKey = contextKey
    }
}

/// Task identity for refreshing the recommendation off the render path.
struct HomeRecommendationRefreshKey: Equatable {
    let dayKey: String
    let timeBucket: String
    let historyToken: UUID
    let sessionCount: Int
    let cardioCount: Int
    let weeklyIntent: HomeWeeklyIntentSnapshot?
    let dashboardActivityReady: Bool
    let weeklySetsGoal: Int
    let trackedMuscles: Set<MuscleGroup>
    let excludedCardioTypes: Set<CardioType>
    let preferredSetsPerExercise: Int
    let trainingGoal: TrainingGoal
    let preferredWorkoutStyle: SuggestedWorkoutStyle
    let weather: WorkoutWeatherSnapshot?
}

extension HomeView {
    @ViewBuilder
    var homeRecommendedForYouCard: some View {
        if let recommendation = recommendationState.recommendation {
            HomeRecommendedForYouCard(
                recommendation: recommendation,
                onStart: { startHomeRecommendation(recommendation) },
                onShowAnother: { showAnotherHomeRecommendation() })
        } else {
            HomeRecommendedForYouLoadingCard()
        }
    }

    var homeRecommendationRefreshKey: HomeRecommendationRefreshKey {
        let now = Date()
        return HomeRecommendationRefreshKey(
            dayKey: Self.dayString(now),
            timeBucket: WorkoutTimeOfDay(date: now).rawValue,
            historyToken: historyRefreshToken,
            sessionCount: sessions.count,
            cardioCount: cardio.count,
            weeklyIntent: weeklyIntent,
            dashboardActivityReady: dashboardActivityReady,
            weeklySetsGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
            trackedMuscles: settings.coachSchedulePreferences.trackedMuscleGroups,
            excludedCardioTypes: settings.excludedCardioTypes,
            preferredSetsPerExercise: settings.coachSchedulePreferences.desiredSetsPerExercise,
            trainingGoal: settings.trainingGoal,
            preferredWorkoutStyle: settings.preferredWorkoutStyle,
            weather: recommendationState.weather)
    }

    func homeRecommendationContextKey(now: Date) -> String {
        let sets = dashboard.volume.reduce(0.0) { $0 + $1.sets }
        let cardioDetail = dashboard.cardioDetail
        return [
            Self.dayString(now),
            WorkoutTimeOfDay(date: now).rawValue,
            historyRefreshToken.uuidString,
            "\(sessions.count)", "\(cardio.count)",
            weeklyIntent?.weekKey ?? "-",
            dashboardActivityReady ? "ready" : "settling",
            "\(Int((sets * 10).rounded()))",
            "\(Int((cardioDetail.moderateEquivalentMinutes * 10).rounded()))",
            "\(Int((cardioDetail.targetMinutes * 10).rounded()))",
            settings.trainingGoal.rawValue,
            settings.preferredWorkoutStyle.rawValue,
        ].joined(separator: ":")
    }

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
            generateHomeRecommendation(weather: recommendationState.weather, now: now,
                                       excludingCurrent: false)
            recommendationState.contextKey = contextKey
        }
        // Weather is best-effort and arrives after the first card render so a
        // location/WeatherKit wait never delays Home.
        let weather = await HomeWeatherProvider.shared.currentWeather()
        guard !Task.isCancelled else { return }
        guard weather != recommendationState.weather else { return }
        recommendationState.weather = weather
        if let current = recommendationState.recommendation,
           current.isOutdoor, let weather, weather.isOutdoorUnsafe {
            generateHomeRecommendation(weather: weather, now: Date(),
                                       excludingCurrent: true)
        } else if recommendationState.recommendation == nil {
            generateHomeRecommendation(weather: weather, now: Date(),
                                       excludingCurrent: false)
        }
    }

    func generateHomeRecommendation(weather: WorkoutWeatherSnapshot?,
                                    now: Date,
                                    excludingCurrent: Bool) {
        var recent = HomeRecommendationHistoryStore.recentIDs(now: now)
        if excludingCurrent, let currentID = recommendationState.recommendation?.id {
            recent.removeAll { $0 == currentID }
            recent.insert(currentID, at: 0)
        }
        let setsByMuscle = Dictionary(uniqueKeysWithValues: dashboard.volume.map {
            ($0.group, $0.sets)
        })
        let input = HomeRecommendationInput.make(
            weeklySetsByMuscle: setsByMuscle,
            trackedMuscles: settings.coachSchedulePreferences.trackedMuscleGroups,
            weeklySetsGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
            cardioMinutes: dashboard.cardioDetail.moderateEquivalentMinutes,
            cardioTargetMinutes: dashboard.cardioDetail.targetMinutes,
            sessions: sessions,
            cardio: cardio,
            mindfulness: mindfulnessSessions,
            excludedCardioTypes: settings.excludedCardioTypes,
            recentRecommendationIDs: recent,
            weather: weather,
            now: now,
            preferredSetsPerExercise: settings.coachSchedulePreferences.desiredSetsPerExercise,
            trainingGoal: settings.trainingGoal,
            preferredWorkoutStyle: settings.preferredWorkoutStyle)
        let recommendation = HomeRecommendationEngine.recommend(input: input)
        recommendationState.recommendation = recommendation
        HomeRecommendationHistoryStore.record(id: recommendation.id, now: now)
    }

    func showAnotherHomeRecommendation() {
        Haptics.selection()
        let now = Date()
        generateHomeRecommendation(weather: recommendationState.weather, now: now,
                                   excludingCurrent: true)
    }

    func startHomeRecommendation(_ recommendation: HomeRecommendation) {
        Haptics.selection()
        switch recommendation.choice {
        case .strength(let routine):
            let plan = EditablePlan.from(
                plan: routine.plan,
                ladder: nil,
                unit: settings.unit,
                warmupMinutes: settings.warmupMinutes,
                cooldownMinutes: settings.cooldownMinutes)
            workoutEditorPlan = plan
        case .cardio(let type, let indoor):
            let duration = recommendation.durationMinutes ?? 20
            if !indoor, type.usesGPS {
                startOutdoorWithGoal(type)
            } else {
                let suggestion = CardioSuggestion(
                    type: type,
                    durationMinutes: duration,
                    intensity: .moderate,
                    indoor: indoor,
                    rationale: recommendation.reason,
                    citationIDs: [CitationRegistry.piercy2018PhysicalActivityGuidelines.id])
                launchSuggestedCardio(suggestion)
            }
        }
    }
}
