import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

/// Structural and policy contracts for the recommendation stability, Coach says
/// time fix, schedule controls, and Calendar tab batch.
struct RecommendationScheduleCalendarGuardTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func exists(_ relativePath: String) -> Bool {
        FileManager.default.fileExists(atPath: root().appendingPathComponent(relativePath).path)
    }

    // MARK: Recommended for You

    @Test func recommendationWaitsForSettledInputsAndDoesNotFlashNewPicks() {
        #expect(!HomeRecommendationLoadingPolicy.canGenerate(activitySettled: false))
        #expect(HomeRecommendationLoadingPolicy.canGenerate(activitySettled: true))
        #expect(HomeRecommendationLoadingPolicy.shouldGenerate(
            current: nil, contextKey: nil, newContextKey: "settled",
            activitySettled: false) == false)
        #expect(HomeRecommendationLoadingPolicy.shouldGenerate(
            current: nil, contextKey: nil, newContextKey: "settled",
            activitySettled: true))
        #expect(!HomeRecommendationLoadingPolicy.shouldGenerate(
            current: nil, contextKey: "settled", newContextKey: "settled",
            activitySettled: true))

        let recommendation = HomeRecommendation(
            id: "cardio.walk.indoor",
            choice: .cardio(type: .walk, indoor: true),
            title: "Indoor Walk",
            reason: "Cardio is short of target.",
            symbol: "figure.walk",
            durationMinutes: 20,
            isOutdoor: false,
            timeOfDay: .afternoon,
            createdAt: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(!HomeRecommendationLoadingPolicy.shouldGenerate(
            current: recommendation, contextKey: "settled",
            newContextKey: "settled", activitySettled: true))
        #expect(HomeRecommendationLoadingPolicy.shouldGenerate(
            current: recommendation, contextKey: "old",
            newContextKey: "settled", activitySettled: true))
    }

    @Test func recommendationCardHasSpinnerFixedHeightAndInfoSheet() throws {
        #expect(LayoutMetrics.recommendedCardHeight >= 180)
        let actions = try source("Cadence/Cadence/Features/Home/HomeView+RecommendationRefresh.swift")
        #expect(actions.contains("HomeRecommendationLoadingPolicy"))
        #expect(actions.contains("dashboardActivityReady"))
        let card = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        #expect(card.contains("ProgressView"))
        #expect(card.contains("LayoutMetrics.recommendedCardHeight"))
        #expect(card.contains("info.circle"))
        #expect(card.contains("home.recommendedForYou.info"))
        #expect(card.contains("HomeRecommendationDetailSheet"))
        #expect(card.contains("home.recommendedForYou.start"))
        #expect(card.contains("home.recommendedForYou.another"))
        #expect(card.contains("home.recommendedForYou.exercises"))
        #expect(!card.contains("lineLimit(2)"))
        #expect(card.contains("fixedSize(horizontal: false, vertical: true)"))
        let loadingCard = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        #expect(loadingCard.contains("home.recommendedForYou.loading"))
    }

    @Test func scheduledTodayCardReplacesRecommendedForYouWithRescheduleAndSecondaryPick() throws {
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("coachSaysPanel"))
        #expect(!content.contains("HomeTodayScheduleCard"),
                "Today keeps only the recommendation/weather card; schedule rows moved out of the body")
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("HomeTodaySchedulePresenter.featured"))
        #expect(recommendation.contains("HomeTodayScheduleCard"))
        #expect(recommendation.contains("homeRecommendAnotherWorkoutCard"))
        let scheduleCard = try source("Cadence/Cadence/Features/Home/HomeTodayScheduleCard.swift")
        #expect(scheduleCard.contains("Your Schedule Today"))
        #expect(scheduleCard.contains("home.scheduleToday.start"))
        #expect(scheduleCard.contains("home.scheduleToday.reschedule"))
        #expect(scheduleCard.contains("home.scheduleToday.time"))
        #expect(scheduleCard.contains("Reschedule"))
        let anotherCard = try source("Cadence/Cadence/Features/Home/HomeRecommendAnotherWorkoutCard.swift")
        #expect(anotherCard.contains("Recommend another workout"))
        #expect(anotherCard.contains("Opens the recommendation details"))
        #expect(!anotherCard.contains("home.recommendAnotherWorkout.start"))
        #expect(!anotherCard.contains("home.recommendAnotherWorkout.another"))
    }

    // MARK: Coach says

    @Test func coachSaysUsesScheduledTodayFacts() throws {
        let prompt = CoachSaysComposer.prompt(for: CoachSaysContext(
            surface: .homeHistory,
            facts: ["Scheduled today: Push Day at 6:00 PM (45 min)."]))
        #expect(prompt.contains("scheduled-today"))
        #expect(prompt.contains("scheduled workout by name and time"))
        #expect(CoachSaysComposer.isSpecific(
            "Your Push Day is scheduled for 6:00 PM today.",
            facts: ["Scheduled today: Push Day at 6:00 PM (45 min)."],
            surface: .homeHistory))
    }

    @Test func coachSaysRejectsContradictoryCurrentAndTypicalTime() {
        let facts = [
            "This week workout history: 2 strength sessions, 0 cardio sessions, 0 yoga sessions.",
            "Current time of day: afternoon.",
            "Typical workout time from history: evening (34 recent workouts at this time).",
        ]
        #expect(!CoachSaysComposer.isSpecific(
            "This afternoon, 34 recent sessions occurred in the evening.",
            facts: facts, surface: .homeHistory))
        #expect(!CoachSaysComposer.isSpecific(
            "This afternoon is when your 34 recent workouts took place in the evening.",
            facts: facts, surface: .homeHistory))
        #expect(CoachSaysComposer.isSpecific(
            "This week includes two strength sessions. Your usual workout time is evening.",
            facts: facts, surface: .homeHistory))
        let disambiguatedFacts = [
            "Current time of day: afternoon.",
            "Typical workout time from history: evening (34 recent workouts happened during the evening, not the current afternoon).",
        ]
        #expect(!CoachSaysComposer.isSpecific(
            "This afternoon, 34 recent sessions occurred in the evening.",
            facts: disambiguatedFacts, surface: .homeHistory))
        let prompt = CoachSaysComposer.prompt(for: CoachSaysContext(
            surface: .homeHistory, facts: facts))
        #expect(prompt.contains("current time of day"))
        #expect(prompt.contains("typical workout time"))
    }

    // MARK: Tab placement and calendar surfaces

    @Test func calendarTabSitsBetweenTodayAndProgress() throws {
        let rootView = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(rootView.contains("case calendar"))
        let workout = try #require(rootView.range(of: "SwiftUI.Tab(\"Today\""))
        let calendar = try #require(rootView.range(of: "SwiftUI.Tab(\"Calendar\""))
        let progress = try #require(rootView.range(of: "SwiftUI.Tab(\"Progress\""))
        #expect(workout.lowerBound < calendar.lowerBound)
        #expect(calendar.lowerBound < progress.lowerBound)
        #expect(rootView.contains(".tag(Tab.calendar)"))
        #expect(rootView.contains("CalendarView()"))
        let localization = try source("Cadence/Cadence/Localizable.xcstrings")
        #expect(localization.contains("\"Calendar\""))
    }

    @Test func calendarViewProvidesMonthNavigationAddEditAndRemove() throws {
        let path = "Cadence/Cadence/Features/Calendar/CalendarView.swift"
        #expect(exists(path))
        let view = try source(path)
        let edit = try source("Cadence/Cadence/Features/Calendar/CalendarEditScheduleView.swift")
        let combined = view + "\n" + edit
        #expect(view.contains("CalendarMonth"))
        #expect(view.contains("calendar.previousMonth"))
        #expect(view.contains("calendar.nextMonth"))
        #expect(view.contains("calendar.addWorkout"))
        #expect(combined.contains("Edit schedule"))
        #expect(combined.contains("Remove"))
        #expect(combined.contains("Remove schedule"))
        #expect(view.contains("Strength routine"))
        #expect(view.contains("Yoga routine"))
        #expect(view.contains("Cardio workout"))
        #expect(view.contains("CalendarScheduleFlowView"))
        #expect(view.contains("ScheduledWorkoutOccurrencePresenter"))
    }

    @Test func scheduleSectionHasRequiredControlsAndForcedMode() throws {
        let path = "Cadence/Cadence/Features/Calendar/ScheduleWorkoutSection.swift"
        #expect(exists(path))
        let section = try source(path)
        #expect(section.contains("Schedule this workout"))
        #expect(section.contains("Repeating"))
        #expect(section.contains("DatePicker"))
        #expect(section.contains("ScheduledWorkoutDefaults.presetMinutes"))
        #expect(section.contains("schedule.minutes"))
        #expect(section.contains("forcedOn"))
        #expect(section.contains(".disabled(forcedOn)"))
        #expect(section.contains("weekday"))
        #expect(section.contains("ScheduledWorkoutDefaults"))
        #expect(section.contains("ScheduledWorkoutStore"))
        #expect(section.contains("accessibilityIdentifier"))
    }

    @Test func everyRoutineAndCardioPlanSurfaceEmbedsSchedule() throws {
        let routineDetail = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
        #expect(!routineDetail.contains("ScheduleWorkoutSection"),
                "calendar entry lives on the Calendar surface, not routine detail")
        let surfaces = [
            "Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift",
            "Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift",
            "Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift",
            "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift",
            "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift",
            "Cadence/Cadence/Features/Home/WorkoutForYouModalityView.swift",
            "Cadence/Cadence/Features/Intervals/IntervalSetupView.swift",
            "Cadence/Cadence/Features/Cardio/CardioLogViews.swift",
        ]
        for path in surfaces {
            var text = try source(path)
            if path.hasSuffix("CustomRoutineEditorView.swift") {
                text += try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
            }
            #expect(text.contains("ScheduleWorkoutSection"), "missing schedule section in \(path)")
        }
    }

    @Test func calendarFlowForcesCheckboxAndRemovesStart() throws {
        let detail = try source("Cadence/Cadence/Features/Library/RoutineDetailView.swift")
        #expect(detail.contains("scheduleOnly"))
        #expect(!detail.contains("forcedOn"))
        #expect(detail.contains("if !scheduleOnly"))
        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift")
        #expect(yoga.contains("scheduleOnly"))
        #expect(yoga.contains("forcedOn"))
        #expect(yoga.contains("if !scheduleOnly"))
        let cardio = try source("Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift")
        #expect(cardio.contains("scheduleOnly"))
        #expect(cardio.contains("if !scheduleOnly"))
        #expect(cardio.contains("forcedOn"))
        let interval = try source("Cadence/Cadence/Features/Intervals/IntervalSetupView.swift")
        #expect(interval.contains("scheduleOnly"))
        #expect(interval.contains("if !scheduleOnly"))
        let editor = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
        #expect(editor.contains("scheduleOnly"))
        #expect(editor.contains("if !scheduleOnly"))
        let builder = try source("Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift")
        #expect(builder.contains("scheduleOnly"))
        #expect(builder.contains("if !scheduleOnly"))
        let flow = try source("Cadence/Cadence/Features/Calendar/CalendarScheduleFlowView.swift")
        #expect(flow.contains("CalendarStrengthPickerView"))
        #expect(flow.contains("CalendarYogaPickerView"))
        #expect(flow.contains("Cardio"))
        #expect(flow.contains("scheduleOnly: true"))
        #expect(flow.contains("rootTabSelection"))
    }
}
