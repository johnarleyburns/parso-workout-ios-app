import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Phase 2 of routine/schedule separation: per-occurrence skip/restore,
/// reschedule lifecycle, the optional repeat end date, and the Today/Calendar
/// surfaces that expose those operations.
struct RoutineSchedulePhase2Tests {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.firstWeekday = 2
        return c
    }

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      _ hour: Int = 9, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day,
                                           hour: hour, minute: minute))!
    }

    private let strengthPlan = EditablePlan(
        title: "Push Day",
        warmupMinutes: 5,
        cooldownMinutes: 5,
        exercises: [
            EditableExercise(name: "Bench Press", sets: [
                EditableSet(targetReps: 8, targetWeight: 60),
            ], notes: "")
        ])

    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath),
                   encoding: .utf8)
    }

    private func exists(_ relativePath: String) -> Bool {
        FileManager.default.fileExists(
            atPath: root().appendingPathComponent(relativePath).path)
    }

    // MARK: - Expansion / presentation

    @Test func startedRescheduledOccurrenceStaysOnMovedDay() {
        let sessionID = UUID()
        let snapshot = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "M/W/F Lift",
            durationMinutes: 45,
            repeatWeekdays: [1, 3],
            status: .scheduled,
            isDeleted: false,
            occurrenceOverrides: [
                ScheduleOccurrenceOverride(
                    occurrenceDayKey: "2026-12-16",
                    status: .started,
                    sessionID: sessionID,
                    rescheduledDate: date(2026, 12, 17, 18),
                    rescheduledDayKey: "2026-12-17",
                    updatedAt: date(2026, 12, 16, 8))
            ])
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let occurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
        #expect(occurrences.map { calendar.component(.day, from: $0.date) }
                == [14, 17, 21, 23, 28, 30])
        let moved = occurrences.first { $0.occurrenceDayKey == "2026-12-16" }
        #expect(moved?.date == date(2026, 12, 17, 18))
        #expect(moved?.status == .started)
        #expect(moved?.sessionID == sessionID)
    }

    @Test func skippedOccurrenceIsRestorableWithoutAppearingInVisibleResults() {
        let snapshot = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "M/W/F Lift",
            durationMinutes: 45,
            repeatWeekdays: [1, 3],
            status: .scheduled,
            isDeleted: false,
            occurrenceOverrides: [
                ScheduleOccurrenceOverride(
                    occurrenceDayKey: "2026-12-16",
                    status: .skipped,
                    updatedAt: date(2026, 12, 15, 12))
            ])
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let visible = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
        #expect(!visible.contains { $0.occurrenceDayKey == "2026-12-16" })

        let skipped = ScheduledWorkoutOccurrencePresenter.skippedMonthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
        #expect(skipped.count == 1)
        #expect(skipped.first?.date == date(2026, 12, 16, 9))
        #expect(skipped.first?.occurrenceDayKey == "2026-12-16")
        #expect(skipped.first?.status == .skipped)
        #expect(skipped.first?.canRestoreOccurrence == true)
        #expect(skipped.first?.canSkipOccurrence == false)

        let today = HomeTodaySchedulePresenter.skippedItems(
            records: [snapshot], now: date(2026, 12, 16, 7), calendar: calendar)
        #expect(today.count == 1)
        #expect(today.first?.occurrenceDayKey == "2026-12-16")
        #expect(today.first?.status == .skipped)
    }

    // MARK: - Store lifecycle

    #if canImport(SwiftData)
    @MainActor
    @Test func occurrenceLifecycleKeepsOriginalKeyAcrossRescheduleStartCompleteRestore() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let anchor = date(2026, 12, 14, 9)
        let payload = try ScheduledWorkoutStore.encode(strengthPlan)
        let row = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Repeating Lift",
                payloadData: payload,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: anchor,
                durationMinutes: 45,
                repeatWeekdays: [1, 3],
                timeZoneIdentifier: "UTC"),
            in: context, now: anchor.addingTimeInterval(-60), calendar: calendar)
        let sessionID = UUID()

        #expect(try ScheduledWorkoutStore.rescheduleOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-16",
            to: date(2026, 12, 17, 18), in: context, calendar: calendar,
            now: date(2026, 12, 15, 12)))
        #expect(try ScheduledWorkoutStore.markStarted(
            recordID: row.id, sessionID: sessionID, in: context,
            occurrenceDayKey: "2026-12-16", now: date(2026, 12, 16, 8),
            calendar: calendar))
        let started = row.occurrenceOverrides.first { $0.occurrenceDayKey == "2026-12-16" }
        #expect(started?.status == .started)
        #expect(started?.sessionID == sessionID)
        #expect(started?.rescheduledDate == date(2026, 12, 17, 18))
        #expect(started?.rescheduledDayKey == "2026-12-17")

        let afterStart = ScheduledWorkoutSnapshot(record: row)
        let moved = ScheduledWorkoutOccurrencePresenter.occurrences(
            of: afterStart, from: date(2026, 12, 16, 0),
            to: date(2026, 12, 18, 0), calendar: calendar)
        #expect(moved.count == 1)
        #expect(moved.first?.date == date(2026, 12, 17, 18))
        #expect(moved.first?.occurrenceDayKey == "2026-12-16")
        #expect(moved.first?.status == .started)

        #expect(try ScheduledWorkoutStore.markAbandoned(
            recordID: row.id, in: context, sessionID: sessionID,
            occurrenceDate: date(2026, 12, 17, 18),
            now: date(2026, 12, 17, 18, 30), calendar: calendar))
        let abandoned = row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        }
        #expect(abandoned?.status == .rescheduled)
        #expect(abandoned?.rescheduledDate == date(2026, 12, 17, 18))
        #expect(abandoned?.sessionID == nil)

        #expect(try ScheduledWorkoutStore.markStarted(
            recordID: row.id, sessionID: sessionID, in: context,
            occurrenceDayKey: "2026-12-16", now: date(2026, 12, 17, 18, 40),
            calendar: calendar))
        // Completing with the moved occurrence date still targets the original
        // occurrence key through the linked session ID.
        #expect(try ScheduledWorkoutStore.markCompleted(
            recordID: row.id, in: context, sessionID: sessionID,
            occurrenceDate: date(2026, 12, 17, 18, 45),
            now: date(2026, 12, 17, 19), calendar: calendar))
        #expect(row.occurrenceOverrides.count == 1)
        #expect(row.occurrenceOverrides.first?.occurrenceDayKey == "2026-12-16")
        #expect(row.occurrenceOverrides.first?.status == .completed)
        let afterCompletion = ScheduledWorkoutSnapshot(record: row)
        #expect(ScheduledWorkoutOccurrencePresenter.occurrences(
            of: afterCompletion, from: date(2026, 12, 16, 0),
            to: date(2026, 12, 18, 0), calendar: calendar).isEmpty)

        #expect(try ScheduledWorkoutStore.restoreOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-16", in: context,
            now: date(2026, 12, 17, 20)))
        let restored = row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        }
        #expect(restored?.status == .scheduled)
        #expect(restored?.rescheduledDate == nil)
        #expect(restored?.rescheduledDayKey == nil)
        let afterRestore = ScheduledWorkoutSnapshot(record: row)
        let original = ScheduledWorkoutOccurrencePresenter.occurrences(
            of: afterRestore, from: date(2026, 12, 16, 0),
            to: date(2026, 12, 17, 0), calendar: calendar)
        #expect(original.first?.date == date(2026, 12, 16, 9))
        #expect(original.first?.status == .scheduled)
    }
    #endif

    // MARK: - UI structure / localization guards

    @Test func phase2ScheduleEditorOffersEndsOnAndPreservesRuleFields() throws {
        let section = try source(
            "Cadence/Cadence/Features/Calendar/ScheduleWorkoutSection.swift")
        #expect(section.contains("Ends on"))
        #expect(section.contains("schedule.repeatEnd"))
        #expect(section.contains("schedule.repeatEndDate"))
        #expect(section.contains("existingRepeatEndDayKey"))
        #expect(section.contains("existingTimeZoneIdentifier"))
        #expect(section.contains("repeatEndDayKey:"))

        let edit = try source(
            "Cadence/Cadence/Features/Calendar/CalendarEditScheduleView.swift")
        #expect(edit.contains("existingRepeatEndDayKey: repeatEndDayKey"))
        #expect(edit.contains("existingTimeZoneIdentifier: timeZoneIdentifier"))

        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        #expect(calendar.contains("repeatEndDayKey: record.repeatEndDayKey"))
        #expect(calendar.contains("timeZoneIdentifier: record.timeZoneIdentifier"))

        let materialize = try source(
            "Cadence/Cadence/Features/Home/HomeView+MaterializePlan.swift")
        #expect(materialize.contains("occurrenceDayKey:"))
        let sessionActions = try source(
            "Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(sessionActions.contains("sessionID: session.id"))
    }

    @Test func phase2TodayAndCalendarExposeOccurrenceActions() throws {
        let card = try source(
            "Cadence/Cadence/Features/Home/HomeTodayScheduleCard.swift")
        #expect(card.contains("home.scheduleToday.skip"))
        #expect(card.contains("onSkip"))
        let skippedPath = "Cadence/Cadence/Features/Home/HomeTodaySkippedScheduleRow.swift"
        #expect(exists(skippedPath))
        if exists(skippedPath) {
            let skippedRow = try source(skippedPath)
            #expect(skippedRow.contains("Skipped today"))
            #expect(skippedRow.contains("home.scheduleToday.skipped.restore"))
        }

        let recommendation = try source(
            "Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("skipOccurrence"))
        #expect(recommendation.contains("restoreOccurrence"))
        #expect(recommendation.contains("OccurrenceRescheduleTarget"))
        #expect(recommendation.contains("startScheduledWorkout(record, occurrenceDayKey:"))

        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        #expect(calendar.contains("contextMenu"))
        #expect(calendar.contains("ScheduledWorkoutStore.skipOccurrence"))
        #expect(calendar.contains("ScheduledWorkoutStore.restoreOccurrence"))
        #expect(calendar.contains("OccurrenceRescheduleView"))
        #expect(calendar.contains("CalendarSkippedOccurrencesSection"))
        let skippedSection = try source(
            "Cadence/Cadence/Features/Calendar/CalendarSkippedOccurrencesSection.swift")
        #expect(skippedSection.contains("Skipped this month"))
        #expect(skippedSection.contains("calendar.skipped.restore"))
        let reschedule = try source(
            "Cadence/Cadence/Features/Calendar/OccurrenceRescheduleView.swift")
        #expect(reschedule.contains("ScheduledWorkoutStore.rescheduleOccurrence"))
        #expect(reschedule.contains("Only this occurrence moves."))
    }

    @Test func phase2LocalizationKeysExistForEveryLocale() throws {
        let data = try Data(contentsOf: root().appendingPathComponent(
            "Cadence/Cadence/Localizable.xcstrings"))
        let object = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(object["strings"] as? [String: Any])
        let keys = [
            "Ends on",
            "Only this occurrence moves. The rest of your schedule stays the same.",
            "Skipped today",
            "Skipped this month",
        ]
        let locales = ["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"]
        for key in keys {
            let entry = try #require(strings[key] as? [String: Any], "missing key \(key)")
            let localizations = try #require(
                entry["localizations"] as? [String: Any], "missing localizations \(key)")
            for locale in locales {
                let localization = try #require(
                    localizations[locale] as? [String: Any],
                    "missing \(locale) for \(key)")
                let unit = try #require(
                    localization["stringUnit"] as? [String: Any],
                    "missing unit \(locale) for \(key)")
                let value = try #require(
                    unit["value"] as? String, "missing value \(locale) for \(key)")
                #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}
