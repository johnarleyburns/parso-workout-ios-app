import Foundation
import Testing

/// Structural guards for the 2026-12-18 follow-up phone requirements:
/// Calendar day selection and "+" schedule menu, restored Home Coach says,
/// and the fixed/reserved Recommended for You height.
struct PhoneFollowUpFieldTest20261218Tests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func calendarDayTapOnlyHighlightsAndPlusOpensScheduleMenu() throws {
        let view = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        #expect(!view.contains("CalendarAddTarget"))
        #expect(!view.contains("@State private var addTarget"))
        #expect(!view.contains("Pick a day and time for this workout"))
        #expect(!view.contains("Choose what to schedule"))
        #expect(!view.contains("confirmationDialog"))

        let dayStart = try #require(view.range(of: "private func dayCell"))
        let dayEnd = try #require(view.range(of: "func rescheduleOccurrence",
                                              range: dayStart.upperBound..<view.endIndex))
        let dayCell = String(view[dayStart.lowerBound..<dayEnd.lowerBound])
        #expect(dayCell.contains("selectedDate = dayStart"))
        #expect(!dayCell.contains("scheduleFlow"))
        #expect(!dayCell.contains("addTarget"))

        #expect(view.contains("Menu {"))
        #expect(view.contains("scheduleMenuButton(\"Strength routine\", kind: .strength"))
        #expect(view.contains("scheduleMenuButton(\"Yoga routine\", kind: .yoga"))
        #expect(view.contains("scheduleMenuButton(\"Cardio workout\", kind: .cardio"))
        #expect(view.contains("calendar.addWorkout"))
        #expect(view.contains("calendar.add.strength"))
        #expect(view.contains("calendar.add.yoga"))
        #expect(view.contains("calendar.add.cardio"))
    }

    @Test func homeRestoresCoachSaysAndReservesFixedRecommendationHeight() throws {
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("coachSaysPanel"))
        #expect(content.contains("CoachSaysView(context: CoachSaysContexts.weeklyHistory(history)"))
        #expect(content.contains("cachePolicy: .daily"))

        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let coach = try #require(scroll.range(of: "dashboardTopContent"))
        let hero = try #require(scroll.range(of: "homeTodayScheduleOrRecommendationContent"))
        let start = try #require(scroll.range(of: "workoutStartControls"))
        #expect(coach.lowerBound < hero.lowerBound)
        #expect(hero.lowerBound < start.lowerBound)

        let cards = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        #expect(cards.components(separatedBy: ".frame(height: CGFloat(LayoutMetrics.recommendedCardHeight), alignment: .topLeading)").count - 1 == 2)
        #expect(!cards.contains(".frame(minHeight: CGFloat(LayoutMetrics.recommendedCardHeight)"))

        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("case .none:\n                HomeRecommendedForYouLoadingCard()"))
    }
}
