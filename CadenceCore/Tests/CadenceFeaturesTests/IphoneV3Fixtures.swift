import Foundation
import CadenceCore
import CadencePhoneFeatures

/// Deterministic iPhone v3 P88–P93 fixtures (test data only; never production
/// history). Friday 09:41 in local America/New_York time.
enum IphoneV3Fixtures {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 2
        return calendar
    }

    static func date(day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day,
                                           hour: hour, minute: minute))!
    }

    static let now = date(day: 18, hour: 9, minute: 41)
    static let observed = date(day: 18, hour: 9, minute: 38)

    static let clearWeather = WorkoutWeatherSnapshot(
        condition: .clear,
        temperatureCelsius: 16.7,
        feelsLikeCelsius: 16.1,
        precipitationChance: 0.05,
        windSpeedKph: 8,
        updatedAt: observed)

    static let stormWeather = WorkoutWeatherSnapshot(
        condition: .thunderstorms,
        temperatureCelsius: 20,
        feelsLikeCelsius: 20,
        precipitationChance: 0.9,
        windSpeedKph: 32,
        updatedAt: observed)

    static func balancedSets(_ sets: Double = 12) -> [MuscleGroup: Double] {
        Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, sets) })
    }

    /// Seven completed lifts on five distinct days with two doubles.
    static func sevenLiftsFiveDaysHistory() -> [HomeActivityHistoryEntry] {
        [
            (14, 7), (15, 7), (15, 17), (16, 7), (17, 7), (17, 17), (18, 8)
        ].map { day, hour in
            HomeActivityHistoryEntry(
                modality: .strength,
                date: date(day: day, hour: hour),
                durationMinutes: 45)
        }
    }

    static func cardioGapInput(weather: WorkoutWeatherSnapshot?) -> HomeRecommendationInput {
        HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(12),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 130,
            cardioTargetMinutes: 150,
            history: sevenLiftsFiveDaysHistory(),
            weather: weather,
            now: now,
            calendar: calendar,
            availableCardioTypes: Set(CardioType.allCases))
    }

    static func latGapInput() -> HomeRecommendationInput {
        HomeRecommendationInput(
            weeklySetsByMuscle: [.lats: 6],
            trackedMuscles: [.lats],
            weeklySetsGoal: 9,
            cardioMinutes: 150,
            cardioTargetMinutes: 150,
            history: [],
            availableEquipment: [.barbell],
            now: now,
            calendar: calendar)
    }

    static func goalsMetInput() -> HomeRecommendationInput {
        HomeRecommendationInput(
            weeklySetsByMuscle: balancedSets(12),
            trackedMuscles: MuscleGroup.defaultTracked,
            weeklySetsGoal: 12,
            cardioMinutes: 150,
            cardioTargetMinutes: 150,
            history: sevenLiftsFiveDaysHistory(),
            weather: clearWeather,
            now: now,
            calendar: calendar,
            availableCardioTypes: Set(CardioType.allCases))
    }

    static let weeklyHistory = HomeWeeklyCoachHistory(
        thisWeek: .init(strengthSessions: 7, cardioSessions: 0, yogaSessions: 0,
                        trainingDays: 5, cardioMinutes: 130, yogaMinutes: 0),
        lastWeek: .init(),
        weekKey: "2026-12-14")

    static func presentationInput(recommendation: HomeRecommendation?,
                                  weather: WorkoutWeatherSnapshot? = nil,
                                  cachedAt: Date? = nil,
                                  preference: Bool = true,
                                  authorized: Bool = true,
                                  weatherStatus: HomeCoachWeatherStatus = .hidden,
                                  weeklyHistory: HomeWeeklyCoachHistory = IphoneV3Fixtures.weeklyHistory,
                                  at: Date = now) -> HomeCoachPresentationInput {
        HomeCoachPresentationInput(
            now: at,
            calendar: calendar,
            isHydrating: false,
            activeSession: nil,
            scheduledItems: [],
            indoorAlternative: nil,
            justSavedWorkoutID: nil,
            hasEligibleCompletedHistory: true,
            hasEligiblePlan: true,
            weeklyHistory: weeklyHistory,
            recommendation: recommendation,
            weather: weather,
            weatherCachedAt: cachedAt,
            weatherPreferenceEnabled: preference,
            weatherAuthorized: authorized,
            unit: .pounds,
            historyRevision: "v3-history",
            sessionStateKey: "none",
            selectedPlanID: nil,
            excludedKeys: [],
            cardioTargetMinutes: 150,
            weatherStatus: weatherStatus)
    }
}
