import SwiftUI
import SwiftData
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ProgressAnalyticsView {
    func prepareProgressData() async {
        let inputs = activeSessions.map { session in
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
        let prSamples = inputs.flatMap { session in
            session.sets.filter { $0.isOwnerSet }.map {
                ExerciseSetSample(exerciseName: $0.exerciseName,
                                  sample: SetSample(weight: $0.weightKg,
                                                    reps: $0.reps,
                                                    date: $0.completedAt,
                                                    isWarmup: $0.isWarmup))
            }
        }
        let formula = settings.formula
        let rule = settings.prRule
        let prepared = await Task.detached(priority: .userInitiated) {
            ProgressPreparedSnapshot(
                strength: StrengthProgress.chartData(from: inputs, formula: formula, prRule: rule),
                prEvents: PRTimeline.events(sets: prSamples, rule: rule, formula: formula))
        }.value
        guard !Task.isCancelled else { return }
        preparedStrengthData = prepared.strength
        preparedPREvents = prepared.prEvents
        // The slower insight facts are prepared once per history snapshot. The
        // chart and PR tabs never depend on this work, so they remain responsive
        // even while the secondary reports are being refreshed.
        await Task.yield()
        preparedFacts = TrainingFacts.make(sessions: activeSessions,
                                           assessments: allAssessments,
                                           goal: settings.trainingGoal,
                                           experience: settings.experienceLevel,
                                           formula: formula)
        let now = Date()
        preparedMuscleHistory = HomeMuscleHistoryPresenter.make(
            sessions: activeSessions,
            since: WeeklyStats.weekStart(now: now),
            now: now)
    }
}
