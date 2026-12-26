#if canImport(SwiftData)
import Foundation
import SwiftData
import CadenceCore

extension HomeRecommendationInput {
    /// Captures value-only history from SwiftData models on the caller's actor.
    /// No managed object crosses into the pure recommendation engine.
    public static func make(weeklySetsByMuscle: [MuscleGroup: Double],
                     trackedMuscles: Set<MuscleGroup>,
                     weeklySetsGoal: Int,
                     cardioMinutes: Double,
                     cardioTargetMinutes: Double,
                     sessions: [WorkoutSession],
                     cardio: [CardioWorkout],
                     mindfulness: [MindfulnessSession],
                     excludedCardioTypes: Set<CardioType> = [],
                     recentRecommendationIDs: [String] = [],
                     weather: WorkoutWeatherSnapshot? = nil,
                     now: Date = Date(),
                     calendar: Calendar = .current,
                     preferredSetsPerExercise: Int = 3,
                     trainingGoal: TrainingGoal = .hypertrophy,
                     preferredWorkoutStyle: SuggestedWorkoutStyle = .fitness,
                     scheduledToday: [HomeScheduledActivity] = []) -> HomeRecommendationInput {
        let history = makeHistory(sessions: sessions, cardio: cardio, mindfulness: mindfulness,
                                  now: now, calendar: calendar)
        return make(weeklySetsByMuscle: weeklySetsByMuscle,
                    trackedMuscles: trackedMuscles,
                    weeklySetsGoal: weeklySetsGoal,
                    cardioMinutes: cardioMinutes,
                    cardioTargetMinutes: cardioTargetMinutes,
                    history: history,
                    excludedCardioTypes: excludedCardioTypes,
                    recentRecommendationIDs: recentRecommendationIDs,
                    weather: weather,
                    now: now,
                    calendar: calendar,
                    preferredSetsPerExercise: preferredSetsPerExercise,
                    trainingGoal: trainingGoal,
                    preferredWorkoutStyle: preferredWorkoutStyle,
                    scheduledToday: scheduledToday)
    }

    /// Value-only initializer used by off-main recommendation generation.
    public static func make(weeklySetsByMuscle: [MuscleGroup: Double],
                     trackedMuscles: Set<MuscleGroup>,
                     weeklySetsGoal: Int,
                     cardioMinutes: Double,
                     cardioTargetMinutes: Double,
                     history: [HomeActivityHistoryEntry],
                     excludedCardioTypes: Set<CardioType> = [],
                     recentRecommendationIDs: [String] = [],
                     weather: WorkoutWeatherSnapshot? = nil,
                     now: Date = Date(),
                     calendar: Calendar = .current,
                     preferredSetsPerExercise: Int = 3,
                     trainingGoal: TrainingGoal = .hypertrophy,
                     preferredWorkoutStyle: SuggestedWorkoutStyle = .fitness,
                     scheduledToday: [HomeScheduledActivity] = [],
                     coachPlan: WorkoutPlan? = nil) -> HomeRecommendationInput {
        HomeRecommendationInput(
            weeklySetsByMuscle: weeklySetsByMuscle,
            trackedMuscles: trackedMuscles,
            weeklySetsGoal: weeklySetsGoal,
            cardioMinutes: cardioMinutes,
            cardioTargetMinutes: cardioTargetMinutes,
            history: history,
            excludedCardioTypes: excludedCardioTypes,
            weather: weather,
            now: now,
            calendar: calendar,
            recentRecommendationIDs: recentRecommendationIDs,
            preferredSetsPerExercise: preferredSetsPerExercise,
            trainingGoal: trainingGoal,
            preferredWorkoutStyle: preferredWorkoutStyle,
            scheduledToday: scheduledToday,
            coachPlan: coachPlan)
    }

    /// Reads the bounded 56-day value history from a background ModelContext
    /// so recommendation generation never traverses SwiftData on the main actor.
    public static func loadHistory(container: ModelContainer?,
                            now: Date = Date(),
                            calendar: Calendar = .current) -> [HomeActivityHistoryEntry] {
        guard let container else { return [] }
        let cutoff = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        let context = ModelContext(container)
        let sessions = (try? context.fetch(FetchDescriptor<WorkoutSession>(
            predicate: #Predicate { $0.deletedAt == nil && $0.date >= cutoff && $0.date <= now }))) ?? []
        let cardio = (try? context.fetch(FetchDescriptor<CardioWorkout>(
            predicate: #Predicate { $0.deletedAt == nil && $0.start >= cutoff && $0.start <= now }))) ?? []
        let mindfulness = (try? context.fetch(FetchDescriptor<MindfulnessSession>(
            predicate: #Predicate { $0.start >= cutoff && $0.start <= now }))) ?? []
        return makeHistory(sessions: sessions, cardio: cardio, mindfulness: mindfulness,
                           now: now, calendar: calendar)
    }

    private static func makeHistory(sessions: [WorkoutSession],
                                    cardio: [CardioWorkout],
                                    mindfulness: [MindfulnessSession],
                                    now: Date,
                                    calendar: Calendar) -> [HomeActivityHistoryEntry] {
        let cutoff = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        var history: [HomeActivityHistoryEntry] = []
        for session in sessions
        where session.deletedAt == nil && session.countsAsStrengthHistory
            && session.completedOwnerWorkingSetCount > 0
            && session.date <= now && session.date >= cutoff {
            history.append(HomeActivityHistoryEntry(
                modality: .strength, date: session.date,
                durationMinutes: session.duration / 60,
                isOwnerOnly: true))
        }
        for workout in cardio
        where workout.deletedAt == nil && workout.end != nil
            && workout.start <= now && workout.start >= cutoff {
            history.append(HomeActivityHistoryEntry(
                modality: .cardio, date: workout.start,
                durationMinutes: workout.duration / 60,
                cardioType: workout.typeValue))
        }
        for session in mindfulness
        where session.kind == .yoga && session.endedAt != nil
            && session.start <= now && session.start >= cutoff {
            history.append(HomeActivityHistoryEntry(
                modality: .yoga, date: session.start,
                durationMinutes: max(0, session.practiceSeconds) / 60))
        }
        history.sort { $0.date > $1.date }
        return history
    }
}
#endif
