#if canImport(SwiftData)
import Foundation
import CadenceCore

public extension HomeRecommendationInput {
    /// Captures value-only history from SwiftData models on the caller's actor.
    /// No managed object crosses into the pure recommendation engine.
    static func make(weeklySetsByMuscle: [MuscleGroup: Double],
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
        let cutoff = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        var history: [HomeActivityHistoryEntry] = []
        for session in sessions
        where session.deletedAt == nil && session.countsAsStrengthHistory
            && session.date <= now && session.date >= cutoff {
            history.append(HomeActivityHistoryEntry(
                modality: .strength, date: session.date,
                durationMinutes: session.duration / 60))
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
        return HomeRecommendationInput(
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
            scheduledToday: scheduledToday)
    }
}
#endif
