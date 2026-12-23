import CadenceCore
import CadenceFeatures
import Foundation

/// The compact history Home suggestions summarize. The fallback copy is
/// deterministic so the card still gives the owner the right week's summary on
/// devices where Apple's on-device model is unavailable.
public struct HomeWeeklyCoachHistory: Equatable, Sendable {
    public struct Week: Equatable, Sendable {
        public let strengthSessions: Int
        public let cardioSessions: Int
        public let yogaSessions: Int
        public let trainingDays: Int
        public let cardioMinutes: Int
        public let yogaMinutes: Int

        public init(strengthSessions: Int = 0, cardioSessions: Int = 0,
                    yogaSessions: Int = 0, trainingDays: Int = 0,
                    cardioMinutes: Int = 0, yogaMinutes: Int = 0) {
            self.strengthSessions = max(0, strengthSessions)
            self.cardioSessions = max(0, cardioSessions)
            self.yogaSessions = max(0, yogaSessions)
            self.trainingDays = max(0, trainingDays)
            self.cardioMinutes = max(0, cardioMinutes)
            self.yogaMinutes = max(0, yogaMinutes)
        }

        public var workoutCount: Int {
            strengthSessions + cardioSessions + yogaSessions
        }

        public var isEmpty: Bool { workoutCount == 0 }
    }

    public let thisWeek: Week
    public let lastWeek: Week
    public let weekKey: String
    /// Optional time/weather/recommendation context for Home suggestions.
    /// Older callers and cached fixtures may omit it.
    public let moment: HomeCoachMoment?
    /// Optional extended cache key context from the settled dashboard snapshot.
    public let refreshContext: HomeCoachRefreshContext?

    public init(thisWeek: Week, lastWeek: Week, weekKey: String,
                moment: HomeCoachMoment? = nil,
                refreshContext: HomeCoachRefreshContext? = nil) {
        self.thisWeek = thisWeek
        self.lastWeek = lastWeek
        self.weekKey = weekKey
        self.moment = moment
        self.refreshContext = refreshContext
    }

    public static func make(sessions: [WorkoutSession],
                            cardio: [CardioWorkout],
                            mindfulness: [MindfulnessSession],
                            now: Date = Date(),
                            weather: WorkoutWeatherSnapshot? = nil,
                            recommendation: HomeRecommendation? = nil,
                            scheduledToday: [HomeScheduledCoachItem] = [],
                            refreshContext: HomeCoachRefreshContext? = nil) -> HomeWeeklyCoachHistory {
        let calendar = MondayFirstCalendar.make()
        let thisStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start
            ?? WeeklyStats.weekStart(now: now)
        let lastStart = calendar.date(byAdding: .day, value: -7, to: thisStart) ?? thisStart
        let this = week(start: thisStart,
                        end: calendar.date(byAdding: .day, value: 7, to: thisStart) ?? now,
                        sessions: sessions, cardio: cardio, mindfulness: mindfulness,
                        now: now, calendar: calendar)
        let last = week(start: lastStart, end: thisStart,
                        sessions: sessions, cardio: cardio, mindfulness: mindfulness,
                        now: now, calendar: calendar)
        let history = activityHistory(sessions: sessions, cardio: cardio,
                                      mindfulness: mindfulness, now: now,
                                      calendar: calendar)
        let habit = WorkoutTimeHabit.make(from: history, now: now, calendar: calendar)
        let moment = HomeCoachMoment(
            currentTimeOfDay: WorkoutTimeOfDay(date: now, calendar: calendar),
            typicalTimeOfDay: habit.typicalTimeOfDay,
            typicalWorkoutCount: habit.typicalTimeOfDay.map { habit.count(for: $0) } ?? 0,
            weather: weather,
            recommendation: recommendation,
            scheduledToday: scheduledToday)
        return HomeWeeklyCoachHistory(
            thisWeek: this, lastWeek: last,
            weekKey: HomeWeeklyIntentSnapshot.weekKey(for: thisStart, calendar: calendar),
            moment: moment,
            refreshContext: refreshContext)
    }

    private static func activityHistory(sessions: [WorkoutSession],
                                        cardio: [CardioWorkout],
                                        mindfulness: [MindfulnessSession],
                                        now: Date,
                                        calendar: Calendar) -> [HomeActivityHistoryEntry] {
        let cutoff = calendar.date(byAdding: .day, value: -56, to: now) ?? now
        var entries: [HomeActivityHistoryEntry] = []
        for session in sessions
        where session.deletedAt == nil && session.countsAsStrengthHistory
            && session.date <= now && session.date >= cutoff {
            entries.append(HomeActivityHistoryEntry(
                modality: .strength, date: session.date,
                durationMinutes: session.duration / 60))
        }
        for workout in cardio
        where workout.deletedAt == nil && workout.end != nil
            && workout.start <= now && workout.start >= cutoff {
            entries.append(HomeActivityHistoryEntry(
                modality: .cardio, date: workout.start,
                durationMinutes: workout.duration / 60,
                cardioType: workout.typeValue))
        }
        for session in mindfulness
        where session.kind == .yoga && session.endedAt != nil
            && session.start <= now && session.start >= cutoff {
            entries.append(HomeActivityHistoryEntry(
                modality: .yoga, date: session.start,
                durationMinutes: max(0, session.practiceSeconds) / 60))
        }
        return entries
    }

    private static func week(start: Date, end: Date,
                             sessions: [WorkoutSession],
                             cardio: [CardioWorkout],
                             mindfulness: [MindfulnessSession],
                             now: Date,
                             calendar: Calendar) -> Week {
        let upper = min(end, now)
        func contains(_ date: Date) -> Bool { date >= start && date < upper }
        let strength = sessions.filter {
            $0.deletedAt == nil && $0.countsAsStrengthHistory && contains($0.date)
        }
        let cardioRows = cardio.filter {
            $0.deletedAt == nil && $0.end != nil && contains($0.start)
        }
        let yogaRows = mindfulness.filter {
            $0.kind == .yoga && $0.endedAt != nil && contains($0.start)
        }
        var days = Set<Date>()
        for session in strength { days.insert(calendar.startOfDay(for: session.date)) }
        for workout in cardioRows { days.insert(calendar.startOfDay(for: workout.start)) }
        for session in yogaRows { days.insert(calendar.startOfDay(for: session.start)) }
        let cardioMinutes = Int((cardioRows.reduce(0.0) { $0 + $1.duration } / 60).rounded())
        let yogaMinutes = Int((yogaRows.reduce(0.0) { $0 + max(0, $1.practiceSeconds) } / 60).rounded())
        return Week(strengthSessions: strength.count,
                    cardioSessions: cardioRows.count,
                    yogaSessions: yogaRows.count,
                    trainingDays: days.count,
                    cardioMinutes: cardioMinutes,
                    yogaMinutes: yogaMinutes)
    }

    public var refreshKey: String {
        var parts = [weekKey,
         "\(thisWeek.workoutCount)", "\(thisWeek.trainingDays)",
         "\(lastWeek.workoutCount)", "\(lastWeek.trainingDays)"]
        if let moment {
            let scheduled = moment.scheduledToday.map {
                "\($0.title)@\($0.timeText)#\($0.durationMinutes)"
            }.joined(separator: "+")
            parts.append((["moment", moment.currentTimeOfDay.rawValue,
                           moment.typicalTimeOfDay?.rawValue ?? "-",
                           "\(moment.typicalWorkoutCount)",
                           moment.weather?.condition.rawValue ?? "-",
                           moment.weather.map { String(Int(($0.temperatureCelsius ?? 0).rounded())) } ?? "-",
                           moment.recommendation?.id ?? "-",
                           "s:\(scheduled)"]).joined(separator: ":"))
        }
        if let refreshContext {
            parts.append("ctx:" + refreshContext.cacheKey)
        }
        return parts.joined(separator: "|")
    }
}

private enum MondayFirstCalendar {
    static func make() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        return calendar
    }
}
