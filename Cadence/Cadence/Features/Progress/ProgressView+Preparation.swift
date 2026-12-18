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
                return ProgressPreparationResult(
                    prepared: ProgressPreparedSnapshot(
                        strength: StrengthProgress.chartData(from: inputs, formula: formula,
                                                             prRule: rule),
                        prEvents: PRTimeline.events(sets: prSamples, rule: rule,
                                                    formula: formula)),
                    facts: TrainingFacts.make(sessions: sessions, assessments: assessments,
                                              now: now, goal: goal, experience: experience,
                                              formula: formula),
                    muscleHistory: HomeMuscleHistoryPresenter.make(
                        sessions: sessions, since: WeeklyStats.weekStart(now: now), now: now))
            }.value
        } else {
            let sessions = activeSessions
            let inputs = progressSessionInputs(sessions)
            let prSamples = progressPRSamples(from: inputs)
            let now = Date()
            result = ProgressPreparationResult(
                prepared: ProgressPreparedSnapshot(
                    strength: StrengthProgress.chartData(from: inputs, formula: formula,
                                                         prRule: rule),
                    prEvents: PRTimeline.events(sets: prSamples, rule: rule,
                                                formula: formula)),
                facts: TrainingFacts.make(sessions: sessions, assessments: allAssessments,
                                          now: now, goal: goal, experience: experience,
                                          formula: formula),
                muscleHistory: HomeMuscleHistoryPresenter.make(
                    sessions: sessions, since: WeeklyStats.weekStart(now: now), now: now))
        }
        guard !Task.isCancelled else { return }
        preparedStrengthData = result.prepared.strength
        preparedPREvents = result.prepared.prEvents
        preparedFacts = result.facts
        preparedMuscleHistory = result.muscleHistory
    }
}
