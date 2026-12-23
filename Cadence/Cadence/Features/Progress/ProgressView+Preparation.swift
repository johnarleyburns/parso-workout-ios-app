import SwiftUI
import SwiftData
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private struct ProgressPreparationResult: Sendable {
    let prepared: ProgressPreparedSnapshot
    let facts: TrainingFacts?
    let muscleHistory: [HomeMuscleHistory]
}

private func progressSessionInputs(_ sessions: [WorkoutSession]) -> [StrengthProgressSessionInput] {
    sessions.map { session in
        StrengthProgressSessionInput(
            date: session.date,
            deleted: session.deletedAt != nil,
            sets: session.orderedSets.compactMap { set in
                guard let name = set.resolvedExerciseName else { return nil }
                return StrengthProgressSetInput(exerciseName: name,
                                                completedAt: set.completedAt,
                                                weightKg: set.effectiveLoadKg,
                                                reps: set.reps,
                                                isWarmup: set.isWarmup,
                                                isOwnerSet: set.isOwnerSet)
            })
    }
}

private func progressPRSamples(from inputs: [StrengthProgressSessionInput]) -> [ExerciseSetSample] {
    inputs.flatMap { session in
        session.sets.filter { $0.isOwnerSet }.map {
            ExerciseSetSample(exerciseName: $0.exerciseName,
                              sample: SetSample(weight: $0.weightKg,
                                                reps: $0.reps,
                                                date: $0.completedAt,
                                                isWarmup: $0.isWarmup))
        }
    }
}


private func progressConsistencySummary(sessionDates: [Date], now: Date,
                                        calendar: Calendar = .current) -> String {
    let end = calendar.date(byAdding: .day, value: 1,
                            to: calendar.startOfDay(for: now)) ?? now
    let rawStart = calendar.date(byAdding: .day, value: -7 * 17, to: end) ?? end
    let start = calendar.dateInterval(of: .weekOfYear, for: rawStart)?.start
        ?? calendar.startOfDay(for: rawStart)
    let display = ConsistencyHeatmapPresenter.display(
        sessionDates: sessionDates,
        range: DateInterval(start: start, end: end),
        calendar: calendar)
    return String(localized: "\(display.trainedDays) days trained",
                  bundle: FeatureLocalization.bundle)
}

extension ProgressAnalyticsView {
    func prepareProgressData() async {
        let formula = settings.formula
        let rule = settings.prRule
        let goal = settings.trainingGoal
        let experience = settings.experienceLevel
        let container = cadenceModelContainer
        let result: ProgressPreparationResult
        if let container {
            // Walk sessions, set relationships, assessments and history once on a
            // background ModelContext; only Sendable value snapshots return.
            result = await Task.detached(priority: .userInitiated) {
                let background = ModelContext(container)
                let sessions = (try? WorkoutRepository.allSessions(background)) ?? []
                let assessments = (try? background.fetch(FetchDescriptor<Assessment>(
                    sortBy: [SortDescriptor(\.date, order: .forward)]))) ?? []
                let inputs = progressSessionInputs(sessions)
                let prSamples = progressPRSamples(from: inputs)
                let now = Date()
                let weekStart = WeeklyStats.weekStart(now: now)
                let weekCardio = (try? WorkoutRepository.cardio(since: weekStart, in: background)) ?? []
                let weekMindfulness = (try? background.fetch(FetchDescriptor<MindfulnessSession>(
                    predicate: #Predicate { $0.start >= weekStart && $0.start <= now }))) ?? []
                let weeklySummary = HomeWeeklyIntentProjection.make(
                    sessions: sessions, cardio: weekCardio, mindfulness: weekMindfulness,
                    weekStart: weekStart, now: now, cardioProfile: nil)
                let consistencyDates = sessions.filter { $0.deletedAt == nil }.map(\.date)
                return ProgressPreparationResult(
                    prepared: ProgressPreparedSnapshot(
                        strength: StrengthProgress.chartData(from: inputs, formula: formula,
                                                             prRule: rule),
                        prEvents: PRTimeline.events(sets: prSamples, rule: rule,
                                                    formula: formula),
                        weeklySummary: weeklySummary,
                        consistencySummary: progressConsistencySummary(sessionDates: consistencyDates,
                                                                       now: now)),
                    facts: TrainingFacts.make(sessions: sessions, assessments: assessments,
                                              now: now, goal: goal, experience: experience,
                                              formula: formula),
                    muscleHistory: HomeMuscleHistoryPresenter.make(
                        sessions: sessions, since: weekStart, now: now))
            }.value
        } else {
            // Previews/tests with no store: publish lightweight empty values
            // instead of walking live SwiftData models on the main actor.
            let now = Date()
            let weekStart = WeeklyStats.weekStart(now: now)
            let consistencyDates = progressHistory.consistencyDates
            result = ProgressPreparationResult(
                prepared: ProgressPreparedSnapshot(
                    strength: StrengthProgress.chartData(from: [], formula: formula,
                                                         prRule: rule),
                    prEvents: [],
                    weeklySummary: HomeWeeklyIntentProjection.make(
                        sessions: [], cardio: [], mindfulness: [],
                        weekStart: weekStart, now: now, cardioProfile: nil),
                    consistencySummary: progressConsistencySummary(sessionDates: consistencyDates,
                                                                   now: now)),
                facts: nil,
                muscleHistory: [])
        }
        guard !Task.isCancelled else { return }
        preparedStrengthData = result.prepared.strength
        preparedPREvents = result.prepared.prEvents
        preparedFacts = result.facts
        preparedMuscleHistory = result.muscleHistory
        preparedWeeklySummary = result.prepared.weeklySummary
        preparedConsistencySummary = result.prepared.consistencySummary
    }
}
