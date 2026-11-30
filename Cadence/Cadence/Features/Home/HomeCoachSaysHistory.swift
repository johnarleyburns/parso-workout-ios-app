import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// A 12-week, Home-only progress digest. It is rebuilt with Home's cached coach
/// snapshot (not on every render) so the weekly Coach says message can lead with
/// a PR, a strong workout, or a clear trend instead of restating zero totals.
struct HomeCoachSaysHistory: Equatable {
    var lastWeekPRs: [String] = []
    var recentPRs: [String] = []
    var progressTrends: [String] = []
    var lastWeekHighlights: [String] = []
    var consistencyLine: String?

    static let empty = HomeCoachSaysHistory()

    static func make(sessions: [WorkoutSession],
                     cardio: [CardioWorkout],
                     settings: AppSettings,
                     now: Date = Date(),
                     calendar: Calendar = .current) -> HomeCoachSaysHistory {
        make(sessions: sessions, cardio: cardio, now: now,
             unit: settings.unit, rule: settings.prRule,
             formula: settings.formula, calendar: calendar)
    }

    static func make(sessions: [WorkoutSession],
                     cardio: [CardioWorkout],
                     now: Date = Date(),
                     unit: MeasurementUnitPreference,
                     rule: PRRule,
                     formula: OneRepMaxFormula,
                     calendar: Calendar = .current) -> HomeCoachSaysHistory {
        let windowStart = now.addingTimeInterval(-12 * 7 * 86_400)
        let strength = sessions.filter {
            $0.deletedAt == nil && $0.date >= windowStart && $0.date <= now
        }
        let cardioWorkouts = cardio.filter {
            $0.deletedAt == nil && $0.start >= windowStart && $0.start <= now
        }
        let samples = strength.flatMap { session in
            session.orderedSets.compactMap { set -> ExerciseSetSample? in
                guard let name = set.resolvedExerciseName,
                      !set.isWarmup, set.isOwnerSet, set.reps > 0,
                      set.effectiveLoadKg > 0 else { return nil }
                return ExerciseSetSample(
                    exerciseName: name,
                    sample: SetSample(weight: set.effectiveLoadKg,
                                      reps: set.reps,
                                      date: set.completedAt,
                                      isWarmup: false))
            }
        }
        let prEvents = PRTimeline.events(sets: samples, rule: rule, formula: formula)
        let weekStart = WeeklyStats.weekStart(now: now)
        let lastWeekStart = calendar.date(byAdding: .day, value: -7, to: weekStart) ?? weekStart
        let lastWeekEnd = weekStart

        var history = HomeCoachSaysHistory()
        history.lastWeekPRs = prEvents
            .filter { $0.date >= lastWeekStart && $0.date < lastWeekEnd && $0.previous != nil }
            .suffix(3)
            .reversed()
            .map { prLine($0, unit: unit) }
        history.recentPRs = prEvents
            .filter { $0.date >= weekStart && $0.previous != nil }
            .suffix(2)
            .reversed()
            .map { prLine($0, unit: unit) }

        let fourWeeksAgo = calendar.date(byAdding: .day, value: -28, to: now) ?? now
        let eightWeeksAgo = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        let byLift = Dictionary(grouping: samples, by: \.exerciseName)
        history.progressTrends = byLift.compactMap { name, samples -> (String, Double)? in
            let recent = samples.filter { $0.sample.date >= fourWeeksAgo }
                .map { PRCalculator.metric($0.sample, rule: .estimated1RM, formula: formula) }
                .max()
            let prior = samples.filter {
                $0.sample.date >= eightWeeksAgo && $0.sample.date < fourWeeksAgo
            }
            .map { PRCalculator.metric($0.sample, rule: .estimated1RM, formula: formula) }
            .max()
            guard let recent, let prior, recent > prior * 1.02 else { return nil }
            return (name, recent - prior)
        }
        .sorted { $0.1 > $1.1 }
        .prefix(3)
        .map { "\($0.0) e1RM up \(Format.weight($0.1, unit: unit)) in the last 4 weeks" }

        let lastWeekStrength = strength.filter { $0.date >= lastWeekStart && $0.date < lastWeekEnd }
        if let best = lastWeekStrength.max(by: { $0.totalVolume < $1.totalVolume }),
           best.totalVolume > 0 {
            history.lastWeekHighlights.append(
                "\(best.title.isEmpty ? "Strength workout" : best.title): \(Format.weight(best.totalVolume, unit: unit, decimals: 0)) volume")
        }
        let lastWeekCardio = cardioWorkouts.filter {
            $0.start >= lastWeekStart && $0.start < lastWeekEnd
        }
        if let distance = lastWeekCardio.compactMap({ workout -> (CardioWorkout, Double)? in
            guard let value = workout.distance, value > 0 else { return nil }
            return (workout, value)
        }).max(by: { $0.1 < $1.1 }) {
            let minutes = max(1, Int(distance.0.duration / 60))
            history.lastWeekHighlights.append(
                "\(distance.0.displayTitle) \(Format.distance(distance.1)) in \(minutes) min")
        }
        if let interval = lastWeekCardio.compactMap(\.intervalSummary).first {
            history.lastWeekHighlights.append(
                "\(interval.protocolName): \(interval.completedRounds) of \(interval.rounds) rounds")
        }

        let workoutDates = strength.map(\.date) + cardioWorkouts.map(\.start)
        history.consistencyLine = consistencyLine(dates: workoutDates,
                                                  now: now,
                                                  calendar: calendar)
        return history
    }

    private static func prLine(_ event: PREvent, unit: MeasurementUnitPreference) -> String {
        "\(event.exerciseName) \(Format.weight(event.weightKg, unit: unit)) × \(event.reps) on \(shortDate(event.date))"
    }

    private static func consistencyLine(dates: [Date],
                                        now: Date,
                                        calendar: Calendar) -> String? {
        guard !dates.isEmpty else { return nil }
        let currentWeek = WeeklyStats.weekStart(now: now)
        var trainedWeeks = 0
        var currentStreak = 0
        var streakOpen = true
        for offset in 0..<12 {
            guard let start = calendar.date(byAdding: .day, value: -7 * offset, to: currentWeek),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { continue }
            let trained = dates.contains { $0 >= start && $0 < end }
            if trained { trainedWeeks += 1 }
            if streakOpen {
                if trained { currentStreak += 1 } else if offset > 0 { streakOpen = false }
            }
        }
        let streak = currentStreak > 1 ? " Current weekly streak: \(currentStreak)." : ""
        return "Weeks trained: \(trainedWeeks) of the last 12.\(streak)"
    }

    private static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
}
