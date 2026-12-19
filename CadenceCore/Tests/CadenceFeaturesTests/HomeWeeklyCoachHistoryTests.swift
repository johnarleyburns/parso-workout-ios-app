#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
@testable import CadenceCore
import CadencePhoneFeatures

@MainActor
struct HomeWeeklyCoachHistoryTests {
    private func context() throws -> ModelContext {
        ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
    }

    @Test func thisWeekHistoryWinsOverLastWeek() throws {
        let ctx = try context()
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        let thisStart = WeeklyStats.weekStart(now: now)
        let lastStart = Calendar.current.date(byAdding: .day, value: -7, to: thisStart)!
        let strength = WorkoutSession(title: "Strength", date: thisStart.addingTimeInterval(3600),
                                      endedAt: thisStart.addingTimeInterval(7200))
        let cardio = CardioWorkout(type: .run, start: thisStart.addingTimeInterval(7200),
                                   end: thisStart.addingTimeInterval(9000))
        let yoga = MindfulnessSession(kind: .yoga, start: thisStart.addingTimeInterval(9000),
                                      endedAt: thisStart.addingTimeInterval(9600),
                                      practiceSeconds: 600)
        let last = WorkoutSession(title: "Last week", date: lastStart.addingTimeInterval(3600),
                                  endedAt: lastStart.addingTimeInterval(7200))
        [strength, last].forEach(ctx.insert)
        ctx.insert(cardio)
        ctx.insert(yoga)
        try ctx.save()

        let history = HomeWeeklyCoachHistory.make(
            sessions: [strength, last], cardio: [cardio], mindfulness: [yoga], now: now)
        #expect(history.thisWeek.strengthSessions == 1)
        #expect(history.thisWeek.cardioSessions == 1)
        #expect(history.thisWeek.yogaSessions == 1)
        #expect(history.thisWeek.trainingDays == 1)
        #expect(history.fallbackText.contains("This week"))
        #expect(history.coachFacts.contains { $0.contains("THIS WEEK") })
    }

    @Test func emptyThisWeekFallsBackToLastWeekAndEncouragement() throws {
        let ctx = try context()
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        let thisStart = WeeklyStats.weekStart(now: now)
        let lastStart = Calendar.current.date(byAdding: .day, value: -7, to: thisStart)!
        let last = WorkoutSession(title: "Last week", date: lastStart.addingTimeInterval(3600),
                                  endedAt: lastStart.addingTimeInterval(7200))
        ctx.insert(last)
        try ctx.save()

        let history = HomeWeeklyCoachHistory.make(
            sessions: [last], cardio: [], mindfulness: [], now: now)
        #expect(history.thisWeek.isEmpty)
        #expect(history.lastWeek.strengthSessions == 1)
        #expect(history.fallbackText.contains("Last week"))
        #expect(history.fallbackText.contains("No workouts yet this week"))
        #expect(history.coachFacts.contains { $0.contains("LAST WEEK") })
        #expect(history.coachFacts.contains { $0.contains("Encourage one") })
    }

    @Test func noRecentHistoryUsesTheGenericInvitation() {
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        let history = HomeWeeklyCoachHistory.make(
            sessions: [], cardio: [], mindfulness: [], now: now)
        #expect(history.thisWeek.isEmpty)
        #expect(history.lastWeek.isEmpty)
        #expect(history.fallbackText.contains("No workouts logged"))
        #expect(history.coachFacts.contains { $0.contains("Invite the user") })
    }

    @Test func makeCapturesTypicalTimeWeatherAndRecommendationForCoachSays() throws {
        let ctx = try context()
        let calendar = Calendar.current
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 8))!
        let sessions = (1...3).map { offset -> WorkoutSession in
            let morning = calendar.date(from: DateComponents(year: 2026, month: 12, day: 15 - offset, hour: 7))!
            let session = WorkoutSession(title: "Morning", date: morning,
                                         endedAt: morning.addingTimeInterval(3600))
            ctx.insert(session)
            return session
        }
        try ctx.save()
        let weather = WorkoutWeatherSnapshot(condition: .clear, temperatureCelsius: 12,
                                             feelsLikeCelsius: 11, precipitationChance: 0.05)
        let recommendation = HomeRecommendation(
            id: "cardio.run.outdoor", choice: .cardio(type: .run, indoor: false),
            title: "Morning Run", reason: "Cardio is 60 minutes short of this week's target.",
            contextNote: "Matches your usual morning routine.", symbol: "figure.run",
            durationMinutes: 30, isOutdoor: true, timeOfDay: .morning,
            weather: weather, createdAt: now)
        let history = HomeWeeklyCoachHistory.make(
            sessions: sessions, cardio: [], mindfulness: [], now: now,
            weather: weather, recommendation: recommendation)
        #expect(history.moment?.currentTimeOfDay == .morning)
        #expect(history.moment?.typicalTimeOfDay == .morning)
        #expect(history.moment?.typicalWorkoutCount == 3)
        #expect(history.coachFacts.contains { $0.localizedCaseInsensitiveContains("cool crisp") })
        #expect(history.coachFacts.contains { $0.contains("Morning Run") })
        #expect(history.fallbackText.localizedCaseInsensitiveContains("cool crisp")
                || history.fallbackText.localizedCaseInsensitiveContains("cool and crisp"))
        let morningOccurrences = history.fallbackText.lowercased()
            .components(separatedBy: "morning").count - 1
        #expect(morningOccurrences == 1,
                "Fallback should not repeat the time word: \(history.fallbackText)")
    }

    @Test func scheduledTodayAppearsInCoachFactsFallbackAndRefreshKey() {
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        let scheduled = [HomeScheduledCoachItem(title: "Push Day", timeText: "6:00 PM",
                                               durationMinutes: 45)]
        let history = HomeWeeklyCoachHistory.make(
            sessions: [], cardio: [], mindfulness: [], now: now,
            scheduledToday: scheduled)
        #expect(history.coachFacts.contains { $0.contains("Scheduled today: Push Day at 6:00 PM (45 min).") })
        #expect(history.fallbackText.contains("Push Day"))
        #expect(history.fallbackText.contains("6:00 PM"))
        #expect(history.refreshKey.contains("Push Day"))
        #expect(history.moment?.scheduledToday == scheduled)
    }

    @Test func deletedRowsAndIncompleteStrengthSessionsDoNotCount() throws {
        let ctx = try context()
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        let start = WeeklyStats.weekStart(now: now)
        let deleted = CardioWorkout(type: .run, start: start.addingTimeInterval(3600),
                                    end: start.addingTimeInterval(5400))
        deleted.deletedAt = now
        let unfinished = WorkoutSession(title: "Open", date: start.addingTimeInterval(7200))
        ctx.insert(deleted)
        ctx.insert(unfinished)
        try ctx.save()

        let history = HomeWeeklyCoachHistory.make(
            sessions: [unfinished], cardio: [deleted], mindfulness: [], now: now)
        #expect(history.thisWeek.isEmpty)
        #expect(history.lastWeek.isEmpty)
    }
}
#endif
