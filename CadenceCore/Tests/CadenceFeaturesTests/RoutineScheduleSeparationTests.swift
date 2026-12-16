import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Phase 1 of routine/schedule separation: a schedule owns temporal rules and
/// per-occurrence state; the routine reference and content snapshot travel
/// separately and legacy rows stay readable without destructive migration.
struct RoutineScheduleSeparationTests {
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

    // MARK: - Routine reference

    @Test func routineReferenceDerivesFromPayloadWithoutDependingOnScheduleRow() throws {
        let customID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let customPayload = ScheduledWorkoutPayload(plan: strengthPlan,
                                                    customRoutineID: customID)
        #expect(customPayload.routineReference == RoutineReference(
            kind: .strengthCustom, identifier: customID.uuidString.lowercased()))

        let personalized = ScheduledWorkoutPayload(
            title: "Upper Body Strength",
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [],
            partnerIDs: [],
            source: .personalized,
            suggestedWorkoutStyleRaw: SuggestedWorkoutStyle.fitness.rawValue)
        #expect(personalized.routineReference.kind == .personalized)

        let cardio = ScheduledWorkoutPayload(cardioType: .run, title: "Easy Run")
        #expect(cardio.routineReference == RoutineReference(kind: .cardio,
                                                            identifier: CardioType.run.rawValue))

        let yogaPayload = CustomYogaRoutinePayload(
            title: "Flow",
            steps: [CustomYogaRoutineStep(poseID: "mountain", holdSeconds: 30)])
        let customYogaID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let customYogaRaw = CustomYogaRoutineFactory.planIDPrefix
            + customYogaID.uuidString.lowercased()
        let customYoga = ScheduledWorkoutPayload(
            title: "Flow",
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [],
            partnerIDs: [],
            source: .routine,
            yogaRoutineID: customYogaRaw,
            yogaRoutinePayload: yogaPayload)
        #expect(customYoga.routineReference == RoutineReference(
            kind: .yogaCustom, identifier: customYogaRaw))

        let builtInYoga = ScheduledWorkoutPayload(
            title: "Sunrise Salute",
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [],
            partnerIDs: [],
            source: .routine,
            yogaRoutineID: "sunrise-salute",
            yogaRoutinePayload: yogaPayload)
        #expect(builtInYoga.routineReference == RoutineReference(
            kind: .yogaBuiltIn, identifier: "sunrise-salute"))

        let builtInStrength = ScheduledWorkoutPayload(plan: strengthPlan)
        #expect(builtInStrength.routineReference.kind == .strengthBuiltIn)
        #expect(!builtInStrength.routineReference.identifier.isEmpty)
    }

    // MARK: - Timezone / end date / occurrence exceptions

    @Test func timezoneExpansionKeepsLocalTimeAcrossDST() {
        // 2026-03-02 is Monday. 09:00 New York = 14:00 UTC before DST;
        // 2026-03-09 is after DST, so 09:00 New York = 13:00 UTC.
        let snapshot = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 3, 2, 14),
            title: "Morning Lift",
            durationMinutes: 45,
            repeatWeekdays: [1],
            status: .scheduled,
            isDeleted: false,
            routineReference: RoutineReference(kind: .strengthCustom,
                                               identifier: "routine-1"),
            timeZoneIdentifier: "America/New_York",
            scheduledDayKey: "2026-03-02")
        let occurrences = ScheduledWorkoutOccurrencePresenter.occurrences(
            of: snapshot,
            from: date(2026, 3, 1, 0),
            to: date(2026, 3, 11, 0),
            calendar: calendar)
        #expect(occurrences.map(\.date) == [
            date(2026, 3, 2, 14),
            date(2026, 3, 9, 13)
        ])
        #expect(occurrences.map(\.occurrenceDayKey) == ["2026-03-02", "2026-03-09"])
        #expect(occurrences.allSatisfy {
            $0.routineReference == RoutineReference(kind: .strengthCustom,
                                                    identifier: "routine-1")
        })
    }

    @Test func repeatEndDayKeyIsInclusiveAndStopsLaterOccurrences() {
        let snapshot = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "M/W/F Lift",
            durationMinutes: 45,
            repeatWeekdays: [1, 3],
            status: .scheduled,
            isDeleted: false,
            repeatEndDayKey: "2026-12-21")
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let days = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
            .map { calendar.component(.day, from: $0.date) }
        #expect(days == [14, 16, 21])
    }

    @Test func skippedOccurrenceHidesOnlyItsOwnDay() {
        let id = UUID()
        let snapshot = ScheduledWorkoutSnapshot(
            id: id,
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
        let days = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
            .map { calendar.component(.day, from: $0.date) }
        #expect(days == [14, 21, 23, 28, 30])
    }

    @Test func completingOneRepeatOccurrenceLeavesFutureOccurrencesVisible() {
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
                    status: .completed,
                    sessionID: UUID(),
                    updatedAt: date(2026, 12, 16, 10))
            ])
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let days = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
            .map { calendar.component(.day, from: $0.date) }
        #expect(days == [14, 21, 23, 28, 30])
    }

    @Test func rescheduledOccurrenceMovesToNewDayAndKeepsOriginalKey() {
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
                    status: .rescheduled,
                    rescheduledDate: date(2026, 12, 17, 18),
                    rescheduledDayKey: "2026-12-17",
                    updatedAt: date(2026, 12, 15, 12))
            ])
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let occurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
        let days = occurrences.map { calendar.component(.day, from: $0.date) }
        #expect(days == [14, 17, 21, 23, 28, 30])
        let moved = occurrences.first { $0.occurrenceDayKey == "2026-12-16" }
        #expect(moved?.date == date(2026, 12, 17, 18))
        #expect(moved?.status == .rescheduled)
    }

    @Test func rescheduledOneOffAppearsInTheNewRange() {
        let snapshot = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "One Off",
            durationMinutes: 30,
            repeatWeekdays: [],
            status: .scheduled,
            isDeleted: false,
            timeZoneIdentifier: "UTC",
            scheduledDayKey: "2026-12-14",
            occurrenceOverrides: [
                ScheduleOccurrenceOverride(
                    occurrenceDayKey: "2026-12-14",
                    status: .rescheduled,
                    rescheduledDate: date(2026, 12, 16, 10),
                    rescheduledDayKey: "2026-12-16",
                    updatedAt: date(2026, 12, 15, 12))
            ])
        let items = ScheduledWorkoutOccurrencePresenter.occurrences(
            of: snapshot,
            from: date(2026, 12, 16, 0),
            to: date(2026, 12, 17, 0),
            calendar: calendar)
        #expect(items.count == 1)
        #expect(items.first?.date == date(2026, 12, 16, 10))
        #expect(items.first?.occurrenceDayKey == "2026-12-14")
        #expect(items.first?.isRepeating == false)
    }

    @Test func restoredOccurrenceReappearsWithScheduledStatus() {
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
                    status: .scheduled,
                    updatedAt: date(2026, 12, 15, 12))
            ])
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let occurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
        #expect(occurrences.contains { $0.occurrenceDayKey == "2026-12-16" })
    }

    @Test func repeatingCompletedRowStillKeepsFutureRepeatsAndLegacyOneOffsStayHidden() {
        let repeating = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "Repeating",
            durationMinutes: 30,
            repeatWeekdays: [1],
            status: .completed,
            isDeleted: false)
        let oneOff = ScheduledWorkoutSnapshot(
            id: UUID(),
            scheduledDate: date(2026, 12, 14, 9),
            title: "One Off Done",
            durationMinutes: 30,
            repeatWeekdays: [],
            status: .completed,
            isDeleted: false)
        let month = CalendarMonth(containing: date(2026, 12, 14), calendar: calendar)
        let occurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [repeating, oneOff], in: month, calendar: calendar)
        #expect(!occurrences.isEmpty)
        #expect(occurrences.allSatisfy { $0.title == "Repeating" })
        #expect(occurrences.map { calendar.component(.day, from: $0.date) } == [14, 21, 28])
    }

    @Test func homeTodayItemsCarryOccurrenceKeyAndStatus() {
        let id = UUID()
        let snapshot = ScheduledWorkoutSnapshot(
            id: id,
            scheduledDate: date(2026, 12, 15, 8),
            title: "Morning",
            durationMinutes: 30,
            repeatWeekdays: [],
            status: .scheduled,
            isDeleted: false)
        let items = HomeTodaySchedulePresenter.items(
            records: [snapshot],
            now: date(2026, 12, 15, 7),
            calendar: calendar)
        #expect(items.count == 1)
        #expect(items.first?.occurrenceDayKey == "2026-12-15")
        #expect(items.first?.status == .scheduled)
    }

    @Test func lifecycleCallSitesPassTheSessionOccurrenceDate() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let materialize = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Home/HomeView+MaterializePlan.swift"), encoding: .utf8)
        #expect(materialize.contains("occurrenceDate: session.date"))
        let sessionActions = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Train/SessionView+Actions.swift"), encoding: .utf8)
        #expect(sessionActions.contains("occurrenceDate: session.date"))
    }

    // MARK: - Production store / export (Apple SwiftData platforms)

    #if canImport(SwiftData)
    @MainActor
    @Test func storePersistsRuleMetadataAndOccurrenceStateWithoutTouchingLegacyRows() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let anchor = date(2026, 12, 14, 9)
        let legacy = ScheduledWorkout(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!,
            scheduledDate: anchor,
            scheduledDayKey: "2026-12-14",
            title: "Old record",
            payloadData: try ScheduledWorkoutStore.encode(strengthPlan),
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion)
        context.insert(legacy)
        try context.save()

        let routineID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
        let payload = try ScheduledWorkoutStore.encode(strengthPlan,
                                                       customRoutineID: routineID)
        var draft = ScheduledWorkoutDraft(
            title: "Morning Lift",
            payloadData: payload,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            scheduledDate: anchor,
            durationMinutes: 45,
            repeatWeekdays: [1, 3],
            timeZoneIdentifier: "UTC",
            repeatEndDayKey: "2026-12-21")
        let created = try ScheduledWorkoutStore.create(
            draft, in: context, now: anchor.addingTimeInterval(-60), calendar: calendar)
        #expect(created.routineReference == RoutineReference(
            kind: .strengthCustom, identifier: routineID.uuidString.lowercased()))
        #expect(created.repeatEndDayKey == "2026-12-21")
        #expect(created.occurrenceOverrides.isEmpty)
        #expect(legacy.routineReference == nil)
        #expect(legacy.repeatEndDayKey == "")

        #expect(try ScheduledWorkoutStore.skipOccurrence(
            recordID: created.id, occurrenceDayKey: "2026-12-16",
            in: context, now: anchor.addingTimeInterval(120)))
        #expect(created.occurrenceOverrides.first?.status == .skipped)

        draft.title = "Evening Lift"
        draft.repeatWeekdays = [2, 4]
        draft.repeatEndDayKey = "2026-12-31"
        draft.routineReference = RoutineReference(kind: .strengthCustom,
                                                  identifier: routineID.uuidString.lowercased())
        #expect(try ScheduledWorkoutStore.update(
            recordID: created.id, with: draft, in: context,
            now: anchor.addingTimeInterval(240), calendar: calendar))
        #expect(created.occurrenceOverrides.first?.status == .skipped,
                "editing the rule must not wipe per-occurrence edits")
        #expect(created.repeatEndDayKey == "2026-12-31")
        #expect(created.routineReference == draft.routineReference)
    }

    @MainActor
    @Test func repeatingCompletionWritesOccurrenceStateInsteadOfCompletingSeries() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let anchor = date(2026, 12, 14, 9)
        let payload = try ScheduledWorkoutStore.encode(strengthPlan)
        let repeating = try ScheduledWorkoutStore.create(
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
        #expect(try ScheduledWorkoutStore.markStarted(
            recordID: repeating.id, sessionID: sessionID, in: context,
            occurrenceDate: anchor, now: anchor, calendar: calendar))
        #expect(repeating.status == .scheduled)
        let started = repeating.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-14"
        }
        #expect(started?.status == .started)
        #expect(started?.sessionID == sessionID)

        #expect(try ScheduledWorkoutStore.markCompleted(
            recordID: repeating.id, in: context,
            occurrenceDate: anchor, now: anchor.addingTimeInterval(1800),
            calendar: calendar))
        #expect(repeating.status == .scheduled)
        #expect(repeating.deletedAt == nil)
        #expect(repeating.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-14"
        }?.status == .completed)
        // The repeating rule continues to expose future occurrences.
        let snapshot = ScheduledWorkoutSnapshot(record: repeating)
        let month = CalendarMonth(containing: anchor, calendar: calendar)
        let occurrences = ScheduledWorkoutOccurrencePresenter.monthOccurrences(
            records: [snapshot], in: month, calendar: calendar)
        #expect(occurrences.map { calendar.component(.day, from: $0.date) }
                == [16, 21, 23, 28, 30])

        // A legacy one-off keeps its original row-level completion behavior.
        let oneOff = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "One Off",
                payloadData: payload,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: anchor,
                durationMinutes: 30,
                timeZoneIdentifier: "UTC"),
            in: context, now: anchor.addingTimeInterval(-60), calendar: calendar)
        #expect(try ScheduledWorkoutStore.markCompleted(
            recordID: oneOff.id, in: context, occurrenceDate: anchor,
            now: anchor.addingTimeInterval(1800), calendar: calendar))
        #expect(oneOff.status == .completed)
    }

    @MainActor
    @Test func skipRescheduleRestoreKeepRowsAndPreserveSnapshots() throws {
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
        let originalPayload = row.payloadData
        let originalDate = row.scheduledDate

        #expect(try ScheduledWorkoutStore.rescheduleOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-16",
            to: date(2026, 12, 17, 18), in: context,
            calendar: calendar, now: anchor.addingTimeInterval(60)))
        let moved = row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        }
        #expect(moved?.status == .rescheduled)
        #expect(moved?.rescheduledDate == date(2026, 12, 17, 18))
        #expect(moved?.rescheduledDayKey == "2026-12-17")

        #expect(try ScheduledWorkoutStore.skipOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-16",
            in: context, now: anchor.addingTimeInterval(120)))
        #expect(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        }?.status == .skipped)

        #expect(try ScheduledWorkoutStore.restoreOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-16",
            in: context, now: anchor.addingTimeInterval(180)))
        let restored = row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        }
        #expect(restored?.status == .scheduled)
        #expect(restored?.rescheduledDate == nil)
        #expect(restored?.rescheduledDayKey == nil)

        let all = try context.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(all.count == 1)
        #expect(row.deletedAt == nil)
        #expect(row.scheduledDate == originalDate)
        #expect(row.payloadData == originalPayload)
    }

    @MainActor
    @Test func updateSchedulesKeepsOccurrenceOverrides() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let anchor = date(2026, 12, 14, 9)
        let routineID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
        let payload = try ScheduledWorkoutStore.encode(strengthPlan,
                                                       customRoutineID: routineID)
        let row = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Push Day",
                payloadData: payload,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: anchor,
                durationMinutes: 45,
                repeatWeekdays: [1],
                timeZoneIdentifier: "UTC"),
            in: context, now: anchor.addingTimeInterval(-60), calendar: calendar)
        #expect(try ScheduledWorkoutStore.skipOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-21",
            in: context, now: anchor))
        let renamed = EditablePlan(
            title: "Push Day Renamed",
            warmupMinutes: 5,
            cooldownMinutes: 5,
            exercises: strengthPlan.exercises)
        let renamedData = try ScheduledWorkoutStore.encode(renamed,
                                                           customRoutineID: routineID)
        let updated = try ScheduledWorkoutStore.updateSchedules(
            matchingRoutineID: routineID,
            legacyTitle: "Push Day",
            title: "Push Day Renamed",
            payloadData: renamedData,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            in: context, now: anchor.addingTimeInterval(120))
        #expect(updated == [row.id])
        #expect(row.title == "Push Day Renamed")
        #expect(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-21"
        }?.status == .skipped)
        #expect(row.routineReference == RoutineReference(
            kind: .strengthCustom, identifier: routineID.uuidString.lowercased()))
    }

    @MainActor
    @Test func exportRoundTripsRoutineAndOccurrenceColumnsAndAcceptsOlderArchives() throws {
        let source = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let anchor = date(2026, 12, 14, 9)
        let routineID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!
        let row = ScheduledWorkout(
            scheduledDate: anchor,
            scheduledDayKey: "2026-12-14",
            timeZoneIdentifier: "UTC",
            title: "Repeating",
            payloadData: try ScheduledWorkoutStore.encode(strengthPlan,
                                                          customRoutineID: routineID),
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            durationMinutes: 45,
            repeatWeekdaysRaw: "1,3",
            routineReference: RoutineReference(kind: .strengthCustom,
                                               identifier: routineID.uuidString.lowercased()),
            repeatEndDayKey: "2026-12-31",
            occurrenceOverrides: [
                ScheduleOccurrenceOverride(
                    occurrenceDayKey: "2026-12-16",
                    status: .skipped,
                    updatedAt: anchor)
            ])
        source.insert(row)
        try source.save()

        let archive = try NativeDatabaseExport.build(from: source)
        let destination = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        _ = try NativeDatabaseExport.merge(archive, in: destination)
        let fetched = try destination.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.routineReference == row.routineReference)
        #expect(fetched.first?.repeatEndDayKey == "2026-12-31")
        #expect(fetched.first?.occurrenceOverrides == row.occurrenceOverrides)

        let stripped: [ExportNativeRecord] = try archive.records.map { record in
            guard record.entity == "ScheduledWorkout",
                  var object = try JSONSerialization.jsonObject(with: record.payload)
                    as? [String: Any] else { return record }
            object.removeValue(forKey: "routineKindRaw")
            object.removeValue(forKey: "routineIdentifier")
            object.removeValue(forKey: "repeatEndDayKey")
            object.removeValue(forKey: "occurrenceStatesData")
            var updated = record
            updated.payload = try JSONSerialization.data(withJSONObject: object)
            return updated
        }
        let legacyDestination = ModelContext(
            try CadenceStore.makeModelContainer(inMemory: true))
        _ = try NativeDatabaseExport.merge(
            ExportNativeDatabase(schemaVersion: archive.schemaVersion,
                                 records: stripped),
            in: legacyDestination)
        let legacy = try legacyDestination.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(legacy.count == 1)
        #expect(legacy.first?.routineReference == nil)
        #expect(legacy.first?.repeatEndDayKey == "")
        #expect(legacy.first?.occurrenceOverrides.isEmpty == true)
    }
    #endif
}
