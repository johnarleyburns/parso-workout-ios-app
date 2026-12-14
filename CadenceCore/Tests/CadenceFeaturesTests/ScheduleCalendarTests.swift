import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Deterministic schedule/calendar regressions. All date math uses an injected
/// Gregorian UTC calendar so the tests pass on every host timezone.
struct ScheduleCalendarTests {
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
                EditableSet(targetReps: 8, targetWeight: 60),
            ], notes: "")
        ])

    private let yogaPose = YogaPose(
        id: "pose-test",
        englishName: "Test Pose",
        sanskritName: "Testasana",
        category: "standing",
        defaultHoldSeconds: 30,
        media: nil,
        text: ["en": YogaPoseText(name: "Test Pose", aliases: [], instructions: "",
                                   cues: [], modifications: [], avoidIf: [], breathCue: "")],
        locales: ["en"])

    private var yogaCatalog: YogaCatalog {
        YogaCatalog(poses: [yogaPose.id: yogaPose], routines: [], locales: ["en"],
                    defaultLocale: "en", schemaVersion: "0.1.0",
                    releaseStatus: "preview")
    }

    private func yogaPlan() -> YogaRoutinePlan {
        YogaRoutinePlan(
            id: "morning-flow",
            title: "Morning Flow",
            summary: "Wake up gently.",
            level: "beginner",
            steps: [
                YogaRoutinePlan.Step(id: 0, pose: yogaPose, holdSeconds: 300,
                                     side: "none", cue: "", section: ""),
                YogaRoutinePlan.Step(id: 1, pose: yogaPose, holdSeconds: 300,
                                     side: "none", cue: "", section: ""),
            ])
    }

    // MARK: - Payload compatibility and it defaults

    @Test func oldStrengthAndCardioPayloadsStillRoundTrip() throws {
        let encodedPlan = try ScheduledWorkoutStore.encode(strengthPlan)
        let decodedPlan = try ScheduledWorkoutStore.decode(
            encodedPlan, version: ScheduledWorkoutStore.currentPayloadVersion)
        #expect(decodedPlan.title == "Push Day")
        #expect(decodedPlan.exercises.first?.name == "Bench Press")

        let encodedCardio = try ScheduledWorkoutStore.encode(cardioType: .run, title: "Easy Run")
        #expect(try ScheduledWorkoutStore.decodeCardioType(
            encodedCardio, version: ScheduledWorkoutStore.currentPayloadVersion) == .run)
    }

    @Test func yogaPayloadRoundTripsThroughTheVersionOneCodec() throws {
        let data = try ScheduledWorkoutStore.encode(yogaPlan: yogaPlan())
        let decoded = try ScheduledWorkoutStore.decodeYogaPlan(
            data, version: ScheduledWorkoutStore.currentPayloadVersion, catalog: yogaCatalog)
        #expect(decoded.title == "Morning Flow")
        #expect(decoded.plannedDurationSeconds == 600)
        #expect(decoded.steps.count == 2)
        // Existing strength/cardio decoders must continue to reject yoga rows
        // rather than mis-reading them as an empty strength plan.
        #expect(throws: ScheduledWorkoutStoreError.self) {
            _ = try ScheduledWorkoutStore.decode(
                data, version: ScheduledWorkoutStore.currentPayloadVersion)
        }
        #expect(throws: ScheduledWorkoutStoreError.self) {
            _ = try ScheduledWorkoutStore.decodeCardioType(
                data, version: ScheduledWorkoutStore.currentPayloadVersion)
        }
    }

    @Test func scheduleDefaultsPreferWorkoutEstimatesAndFallbackToThirty() {
        #expect(ScheduledWorkoutDefaults.presetMinutes == [15, 30, 45, 60])
        #expect(ScheduledWorkoutDefaults.fallbackMinutes == 30)
        #expect(ScheduledWorkoutDefaults.minutes(estimate: 45) == 45)
        #expect(ScheduledWorkoutDefaults.minutes(estimate: nil) == 30)
        #expect(ScheduledWorkoutDefaults.minutes(estimate: 0) == 30)
        #expect(ScheduledWorkoutDefaults.yogaMinutes(plannedDurationSeconds: 600) == 10)
        #expect(ScheduledWorkoutDefaults.yogaMinutes(plannedDurationSeconds: 61) == 2)
        #expect(ScheduledWorkoutDefaults.yogaMinutes(plannedDurationSeconds: 0) == 30)
        let intervalPlan = IntervalPlan.tabata()
        #expect(ScheduledWorkoutDefaults.cardioMinutes(intervalPlan: intervalPlan)
                == max(1, Int((intervalPlan.totalDuration / 60).rounded())))
        #expect(ScheduledWorkoutDefaults.cardioMinutes(intervalPlan: nil) == 30)
        #expect(ScheduledWorkoutDefaults.minutes(fromText: " 42 ") == 42)
        #expect(ScheduledWorkoutDefaults.minutes(fromText: "0") == nil)
        #expect(ScheduledWorkoutDefaults.minutes(fromText: "abc") == nil)
    }

    @Test func strengthEstimateIsAvailableFromTheSharedEstimator() throws {
        let estimate = WorkoutDurationEstimator.estimate(plan: strengthPlan, workSecondsSamples: [])
        #expect(estimate != nil)
        #expect(ScheduledWorkoutDefaults.minutes(estimate: estimate?.minutes) == estimate?.minutes)
    }

    // MARK: - Recurrence and month grid

    @Test func monthNavigationMovesAcrossYearBoundaries() {
        let december = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        #expect(december.year == 2026 && december.month == 12)
        let january = december.next(calendar: calendar)
        #expect(january.year == 2027 && january.month == 1)
        #expect(january.previous(calendar: calendar) == december)

        let dates = december.dates(calendar: calendar)
        #expect(dates.count == 42)
        #expect(dates.contains { calendar.component(.day, from: $0) == 1
            && calendar.component(.month, from: $0) == 12 })
        #expect(dates == dates.sorted())
    }

    @Test func legacyScheduledRecordAppearsOnItsDateWithDefaultDuration() {
        let legacy = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 18, 30),
            title: "Legacy Lift",
            durationMinutes: 30,
            repeatWeekdays: [],
            status: .scheduled,
            isDeleted: false)
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let items = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [legacy], in: month, calendar: calendar)
        #expect(items.count == 1)
        #expect(items.first?.recordID == legacy.id)
        #expect(items.first?.title == "Legacy Lift")
        #expect(items.first?.durationMinutes == 30)
        #expect(items.first?.date == date(2026, 12, 14, 18, 30))
    }

    @Test func repeatingScheduleExpandsAcrossMonthsOnSelectedWeekdays() {
        // 2026-12-14 is a Monday. Repeat Monday + Wednesday at 09:00.
        let record = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "Repeating Strength",
            durationMinutes: 45,
            repeatWeekdays: [1, 3],
            status: .scheduled,
            isDeleted: false)
        let december = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let decOccurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [record], in: december, calendar: calendar)
        let days = decOccurrences.map { calendar.component(.day, from: $0.date) }
        #expect(days == [14, 16, 21, 23, 28, 30])
        #expect(decOccurrences.allSatisfy {
            calendar.component(.hour, from: $0.date) == 9
            && $0.durationMinutes == 45
        })

        let january = CalendarMonth(containing: date(2027, 1, 1), calendar: calendar)
        let janOccurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [record], in: january, calendar: calendar)
        #expect(janOccurrences.count == 8)
        #expect(janOccurrences.allSatisfy {
            [1, 3].contains(ScheduleWeekday.isoWeekday(for: $0.date, calendar: calendar))
        })
        #expect(janOccurrences.first?.date == date(2027, 1, 4, 9))
    }

    @Test func recurrenceDoesNotAppearBeforeItsStartDateAndHiddenRecordsStayOff() {
        // Wednesday start date; repeating Monday/Wednesday starts on that date.
        let record = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 16, 7, 15),
            title: "Later Start",
            durationMinutes: 30,
            repeatWeekdays: [1, 3],
            status: .scheduled,
            isDeleted: false)
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let days = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [record], in: month, calendar: calendar)
            .map { calendar.component(.day, from: $0.date) }
        #expect(days.first == 16)
        #expect(!days.contains(14))

        let hidden = ScheduledWorkoutSnapshot(
            id: UUID(), scheduledDate: date(2026, 12, 14),
            title: "Done", durationMinutes: 30, repeatWeekdays: [],
            status: .completed, isDeleted: false)
        let deleted = ScheduledWorkoutSnapshot(
            id: UUID(), scheduledDate: date(2026, 12, 14),
            title: "Deleted", durationMinutes: 30, repeatWeekdays: [],
            status: .scheduled, isDeleted: true)
        #expect(ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [hidden, deleted], in: month, calendar: calendar).isEmpty)
    }

    @Test func weekdayRawFormattingIsStableAndIgnoresInvalidValues() {
        #expect(ScheduleWeekday.encode([3, 1, 1, 7]) == "1,3,7")
        #expect(ScheduleWeekday.parse("7, 2,0,9,2") == [2, 7])
        #expect(ScheduleWeekday.parse("") == [])
        let monday = date(2026, 12, 14)
        #expect(ScheduleWeekday.isoWeekday(for: monday, calendar: calendar) == 1)
        let sunday = date(2026, 12, 20)
        #expect(ScheduleWeekday.isoWeekday(for: sunday, calendar: calendar) == 7)
    }

    // MARK: - Production store create/update/remove

    #if canImport(SwiftData)
    @MainActor
    @Test func storeCreatesUpdatesAndSoftRemovesWithoutDestroyingLegacyRows() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let start = date(2026, 12, 14, 9)
        let legacy = ScheduledWorkout(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!,
            scheduledDate: start,
            scheduledDayKey: "2026-12-14",
            title: "Old record",
            payloadData: try ScheduledWorkoutStore.encode(strengthPlan),
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion)
        context.insert(legacy)
        try context.save()
        #expect(legacy.durationMinutes == 30)
        #expect(legacy.repeatWeekdays.isEmpty)

        let draft = ScheduledWorkoutDraft(
            title: "Morning Lift",
            payloadData: try ScheduledWorkoutStore.encode(strengthPlan),
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            scheduledDate: start,
            durationMinutes: 45,
            repeatWeekdays: [1, 3],
            timeZoneIdentifier: "UTC")
        var created = try ScheduledWorkoutStore.create(draft, in: context,
                                                       now: start.addingTimeInterval(-60),
                                                       calendar: calendar)
        #expect(created.title == "Morning Lift")
        #expect(created.durationMinutes == 45)
        #expect(created.repeatWeekdays == [1, 3])
        #expect(created.scheduledDayKey == "2026-12-14")
        #expect(try ScheduledWorkoutStore.active(in: context).count == 2)

        var updated = draft
        updated.title = "Evening Lift"
        updated.scheduledDate = date(2026, 12, 15, 18, 30)
        updated.durationMinutes = 60
        updated.repeatWeekdays = [2, 4]
        updated.timeZoneIdentifier = "UTC"
        let changed = try ScheduledWorkoutStore.update(recordID: created.id, with: updated,
                                                       in: context,
                                                       now: start.addingTimeInterval(120),
                                                       calendar: calendar)
        #expect(changed)
        #expect(created.title == "Evening Lift")
        #expect(created.scheduledDate == date(2026, 12, 15, 18, 30))
        #expect(created.scheduledDayKey == "2026-12-15")
        #expect(created.durationMinutes == 60)
        #expect(created.repeatWeekdays == [2, 4])

        #expect(try ScheduledWorkoutStore.cancel(recordID: created.id, in: context))
        let all = try context.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(all.count == 2, "cancel must soft-delete, never erase rows")
        #expect(all.first { $0.id == created.id }?.status == .cancelled)
        #expect(all.first { $0.id == created.id }?.deletedAt != nil)
        #expect(all.first { $0.id == legacy.id }?.title == "Old record")

        created = all.first { $0.id == created.id }!
        #expect(created.status == .cancelled)
        let visible = try ScheduledWorkoutStore.active(in: context)
        #expect(visible.map(\.id) == [legacy.id])
    }

    @MainActor
    @Test func exportArchiveRoundTripsNewScheduleFieldsAndOldRows() throws {
        let source = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let row = ScheduledWorkout(
            scheduledDate: date(2026, 12, 14, 9),
            scheduledDayKey: "2026-12-14",
            title: "Repeating",
            payloadData: try ScheduledWorkoutStore.encode(strengthPlan),
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            durationMinutes: 45,
            repeatWeekdaysRaw: "1,3")
        source.insert(row)
        try source.save()
        let archive = try NativeDatabaseExport.build(from: source)
        let destination = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        _ = try NativeDatabaseExport.merge(archive, in: destination)
        let fetched = try destination.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.durationMinutes == 45)
        #expect(fetched.first?.repeatWeekdays == [1, 3])

        // Archives written before Calendar lack the additive fields. They must
        // still import and receive the safe defaults instead of failing.
        let strippedRecords: [ExportNativeRecord] = try archive.records.map { record in
            guard record.entity == "ScheduledWorkout",
                  var object = try JSONSerialization.jsonObject(with: record.payload)
                    as? [String: Any] else { return record }
            object.removeValue(forKey: "durationMinutes")
            object.removeValue(forKey: "repeatWeekdaysRaw")
            var updated = record
            updated.payload = try JSONSerialization.data(withJSONObject: object)
            return updated
        }
        let legacyArchive = ExportNativeDatabase(schemaVersion: archive.schemaVersion,
                                                 records: strippedRecords)
        let legacyDestination = ModelContext(
            try CadenceStore.makeModelContainer(inMemory: true))
        _ = try NativeDatabaseExport.merge(legacyArchive, in: legacyDestination)
        let legacyFetched = try legacyDestination.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(legacyFetched.count == 1)
        #expect(legacyFetched.first?.durationMinutes == 30)
        #expect(legacyFetched.first?.repeatWeekdaysRaw == "")
    }
    #endif
}
