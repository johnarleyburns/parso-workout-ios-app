import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeTodayScheduleTests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.firstWeekday = 2
        return c
    }

    private func date(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day,
                                           hour: hour, minute: minute))!
    }

    @Test func todayItemsExpandRepeatingSchedulesAndKeepOnlyVisibleOccurrences() {
        let now = date(12, 15, 12) // Tuesday
        let oneOff = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(12, 15, 18),
            title: "Evening Lift",
            durationMinutes: 45,
            status: .scheduled)
        let repeating = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(12, 14, 7),
            title: "Morning Cardio",
            durationMinutes: 20,
            repeatWeekdays: [ScheduleWeekday.isoWeekday(for: now, calendar: calendar)],
            status: .scheduled)
        let completed = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(12, 15, 9),
            title: "Done",
            status: .completed)
        let tomorrow = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(12, 16, 9),
            title: "Tomorrow",
            status: .scheduled)

        let items = HomeTodaySchedulePresenter.items(
            records: [oneOff, repeating, completed, tomorrow],
            modalities: [oneOff.id: .strength, repeating.id: .cardio],
            now: now, calendar: calendar)
        #expect(items.map(\.title) == ["Morning Cardio", "Evening Lift"])
        #expect(items.map(\.modality) == [.cardio, .strength])
        #expect(items.first?.isRepeating == true)
        #expect(items.first?.scheduledDate == date(12, 15, 7))
        #expect(items.last?.durationMinutes == 45)
    }

    @Test func featuredPrefersTheNextUpcomingItemAndFallsBackToEarliest() {
        let now = date(12, 15, 12)
        let first = HomeTodayScheduledItem(
            recordID: UUID(), occurrenceID: "first", title: "Morning",
            scheduledDate: date(12, 15, 8), durationMinutes: 30,
            isRepeating: false, modality: .cardio)
        let second = HomeTodayScheduledItem(
            recordID: UUID(), occurrenceID: "second", title: "Evening",
            scheduledDate: date(12, 15, 18), durationMinutes: 45,
            isRepeating: false, modality: .strength)

        #expect(HomeTodaySchedulePresenter.featured([first, second], now: now)?.id == second.id)
        #expect(HomeTodaySchedulePresenter.featured([first], now: now)?.id == first.id)
        #expect(HomeTodaySchedulePresenter.featured([], now: now) == nil)
    }

    @Test func coachAndRecommendationContextsCarryScheduleValues() {
        let single = HomeTodayScheduledItem(
            recordID: UUID(), occurrenceID: "item", title: "Push Day",
            scheduledDate: date(12, 15, 18), durationMinutes: 45,
            isRepeating: false, modality: .strength)
        let coach = HomeTodaySchedulePresenter.coachItems(
            [single], calendar: calendar, locale: Locale(identifier: "en_US"))
        #expect(coach.count == 1)
        #expect(coach.first?.title == "Push Day")
        #expect(coach.first?.durationMinutes == 45)
        #expect(coach.first?.timeText.contains("6") == true)

        let contexts = HomeTodaySchedulePresenter.recommendationContexts([single])
        #expect(contexts == [
            HomeScheduledActivity(title: "Push Day", modality: .strength,
                                  scheduledDate: date(12, 15, 18))
        ])
    }

    @Test func scheduleModalityIsDerivedFromTheSavedPayload() throws {
        let strengthPlan = EditablePlan(
            title: "Push Day", warmupMinutes: 0, cooldownMinutes: 0,
            exercises: [EditableExercise(name: "Bench Press",
                                         sets: [EditableSet(targetReps: 8, targetWeight: 60)],
                                         notes: "")])
        let strength = try ScheduledWorkoutStore.decodePayload(
            ScheduledWorkoutStore.encode(strengthPlan),
            version: ScheduledWorkoutStore.currentPayloadVersion)
        #expect(strength.modality == .strength)

        let cardio = try ScheduledWorkoutStore.decodePayload(
            ScheduledWorkoutStore.encode(cardioType: .run, title: "Easy Run"),
            version: ScheduledWorkoutStore.currentPayloadVersion)
        #expect(cardio.modality == .cardio)

        let yogaPayload = CustomYogaRoutinePayload(
            title: "Flow",
            steps: [CustomYogaRoutineStep(poseID: "mountain", holdSeconds: 30)])
        let yoga = try ScheduledWorkoutStore.decodePayload(
            ScheduledWorkoutStore.encode(yogaPayload: yogaPayload),
            version: ScheduledWorkoutStore.currentPayloadVersion)
        #expect(yoga.modality == .yoga)
    }
}
