import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Pure schedule/edit-model regressions for the release field bugfix batch.
struct ReleaseScheduleEditingTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.firstWeekday = 2
        return c
    }

    private func date(_ year: Int, _ month: Int, _ day: Int,
                      _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day,
                                           hour: hour, minute: minute, second: second))!
    }

    @Test func defaultScheduleTimeRoundsToNearestQuarterHour() {
        func rounded(_ h: Int, _ m: Int, _ s: Int = 0) -> (Int, Int) {
            let result = ScheduledWorkoutDefaults.roundedToNearestQuarterHour(
                date(2026, 12, 14, h, m, s), calendar: calendar)
            let parts = calendar.dateComponents([.hour, .minute], from: result)
            return (parts.hour ?? -1, parts.minute ?? -1)
        }
        #expect(rounded(9, 0) == (9, 0))
        #expect(rounded(9, 7, 29) == (9, 0))
        #expect(rounded(9, 7, 30) == (9, 15))
        #expect(rounded(9, 8) == (9, 15))
        #expect(rounded(9, 22, 29) == (9, 15))
        #expect(rounded(9, 23) == (9, 30))
        #expect(rounded(9, 37, 30) == (9, 45))
        #expect(rounded(9, 52, 30) == (10, 0))
        #expect(rounded(23, 53) == (0, 0))
        let result = ScheduledWorkoutDefaults.roundedToNearestQuarterHour(
            date(2026, 12, 14, 23, 53), calendar: calendar)
        #expect(calendar.component(.day, from: result) == 15)
        let defaultDate = ScheduledWorkoutDefaults.defaultDate(
            now: date(2026, 12, 14, 14, 38), calendar: calendar)
        #expect(calendar.component(.minute, from: defaultDate) == 45)
    }

    @Test func durationPillDefaultsToCustomWhenAnEstimateExists() {
        #expect(ScheduledWorkoutDefaults.durationChoice(estimate: 42) == .custom)
        #expect(ScheduledWorkoutDefaults.durationChoice(estimate: 30) == .custom)
        #expect(ScheduledWorkoutDefaults.durationChoice(estimate: nil) == .preset(30))
        #expect(ScheduledWorkoutDefaults.durationChoice(estimate: 0) == .preset(30))
        #expect(ScheduledWorkoutDefaults.durationChoice(
            estimate: 42, existingMinutes: 15) == .preset(15))
        #expect(ScheduledWorkoutDefaults.durationChoice(
            estimate: 42, existingMinutes: 42) == .custom)
    }

    @Test func calendarEditableWorkoutDecodesEditsAndReencodesEveryKind() throws {
        let plan = EditablePlan(
            title: "Push Day", warmupMinutes: 5, cooldownMinutes: 5,
            exercises: [EditableExercise(name: "Bench Press",
                                         sets: [EditableSet(targetReps: 8, targetWeight: 60)],
                                         notes: "")])
        let routineID = UUID()
        let strengthData = try ScheduledWorkoutStore.encode(plan, customRoutineID: routineID)
        var strength = try CalendarEditableWorkout(
            title: "Push Day", payloadData: strengthData,
            payloadVersion: ScheduledWorkoutPayload.currentVersion)
        strength.title = "Renamed Push"
        var editedPlan = try #require(strength.strengthPlan)
        editedPlan.exercises[0].sets[0].targetReps = 10
        editedPlan.exercises.append(EditableExercise(
            name: "Row", sets: [EditableSet(targetReps: 12, targetWeight: 40)], notes: ""))
        strength.strengthPlan = editedPlan
        let encodedStrength = try #require(strength.payloadData)
        let decodedStrength = try ScheduledWorkoutStore.decode(
            encodedStrength, version: ScheduledWorkoutPayload.currentVersion)
        #expect(decodedStrength.title == "Renamed Push")
        #expect(decodedStrength.exercises.count == 2)
        #expect(decodedStrength.exercises[0].sets[0].targetReps == 10)
        let rawStrength = try ScheduledWorkoutStore.decodePayload(
            encodedStrength, version: ScheduledWorkoutPayload.currentVersion)
        #expect(rawStrength.customRoutineID == routineID)

        let cardioData = try ScheduledWorkoutStore.encode(cardioType: .run, title: "Easy Run")
        var cardio = try CalendarEditableWorkout(
            title: "Easy Run", payloadData: cardioData,
            payloadVersion: ScheduledWorkoutPayload.currentVersion)
        cardio.title = "Tempo Run"
        cardio.cardioType = .cycle
        let encodedCardio = try #require(cardio.payloadData)
        #expect(try ScheduledWorkoutStore.decodeCardioType(
            encodedCardio, version: ScheduledWorkoutPayload.currentVersion) == .cycle)

        let yogaPayload = CustomYogaRoutinePayload(
            title: "Flow",
            steps: [CustomYogaRoutineStep(poseID: "mountain", holdSeconds: 30)])
        let yogaData = try ScheduledWorkoutStore.encode(yogaPayload: yogaPayload,
                                                        routineID: "custom-yoga-1")
        var yoga = try CalendarEditableWorkout(
            title: "Flow", payloadData: yogaData,
            payloadVersion: ScheduledWorkoutPayload.currentVersion)
        yoga.title = "Evening Flow"
        var editedYoga = try #require(yoga.yogaPayload)
        editedYoga.steps[0].holdSeconds = 45
        yoga.yogaPayload = editedYoga
        let encodedYoga = try #require(yoga.payloadData)
        let rawYoga = try ScheduledWorkoutStore.decodePayload(
            encodedYoga, version: ScheduledWorkoutPayload.currentVersion)
        #expect(rawYoga.title == "Evening Flow")
        #expect(rawYoga.yogaRoutineID == "custom-yoga-1")
        #expect(rawYoga.yogaRoutinePayload?.steps.first?.holdSeconds == 45)
    }

    @Test func customRoutineEditorSharesStableRoutineIdentityWithSchedules() throws {
        let editor = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
            + "\n" + source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
        #expect(editor.contains("draftRoutineID"))
        #expect(editor.contains("CustomRoutineStore.create(plan, id: draftRoutineID"))
        let schedule = try source("Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
        #expect(schedule.contains("customRoutineID: draftRoutineID"))
        #expect(schedule.contains("additionalRoutineIDs"))
        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift")
        #expect(yoga.contains("draftRoutineID"))
        #expect(yoga.contains("CustomYogaRoutineStore.create(\n                    payload, id: draftRoutineID"))
    }

    #if canImport(SwiftData)
    @MainActor
    @Test func legacyPlanDerivedRoutineIdentityStillUpdatesScheduleOnRename() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let rowID = UUID()
        let legacyPlanID = UUID()
        let start = date(2026, 12, 14, 18, 0)
        let plan = EditablePlan(
            title: "Old Routine", warmupMinutes: 0, cooldownMinutes: 0,
            exercises: [EditableExercise(name: "Squat",
                                         sets: [EditableSet(targetReps: 5, targetWeight: 80)],
                                         notes: "")])
        // Schedules created from Find before the routine row ID fix carry the
        // plan-derived UUID even though the CustomRoutine row has another ID.
        let oldData = try ScheduledWorkoutStore.encode(plan, customRoutineID: legacyPlanID)
        let created = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(title: "Old Routine", payloadData: oldData,
                                  payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                                  scheduledDate: start, durationMinutes: 45,
                                  timeZoneIdentifier: "UTC"),
            in: context, calendar: calendar)
        var edited = plan
        edited.title = "Renamed Routine"
        let newData = try ScheduledWorkoutStore.encode(edited, customRoutineID: rowID)
        let updated = try ScheduledWorkoutStore.updateSchedules(
            matchingRoutineID: rowID,
            additionalRoutineIDs: [legacyPlanID],
            legacyTitle: "Old Routine",
            title: "Renamed Routine",
            payloadData: newData,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            in: context)
        #expect(updated == [created.id])
        #expect(created.title == "Renamed Routine")
        #expect(try ScheduledWorkoutStore.decodePayload(created.payloadData,
                                                        version: created.payloadVersion)
            .customRoutineID == rowID)
    }

    @MainActor
    @Test func editingRoutineScheduleUpdatesExistingRowInPlaceWithoutDeleting() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        let routineID = UUID()
        let plan = EditablePlan(
            title: "Old Routine", warmupMinutes: 0, cooldownMinutes: 0,
            exercises: [EditableExercise(name: "Squat",
                                         sets: [EditableSet(targetReps: 5, targetWeight: 80)],
                                         notes: "")])
        let oldData = try ScheduledWorkoutStore.encode(plan, customRoutineID: routineID)
        let start = date(2026, 12, 14, 18, 0)
        let created = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(title: "Old Routine", payloadData: oldData,
                                  payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                                  scheduledDate: start, durationMinutes: 45,
                                  repeatWeekdays: [1, 3], timeZoneIdentifier: "UTC"),
            in: context, calendar: calendar)
        let legacyData = try ScheduledWorkoutStore.encode(plan)
        let legacy = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(title: "Old Routine", payloadData: legacyData,
                                  payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                                  scheduledDate: start.addingTimeInterval(3600),
                                  durationMinutes: 30, repeatWeekdays: [],
                                  timeZoneIdentifier: "UTC"),
            in: context, calendar: calendar)
        let unrelated = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(title: "Other", payloadData: legacyData,
                                  payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                                  scheduledDate: start.addingTimeInterval(7200),
                                  durationMinutes: 30, repeatWeekdays: [],
                                  timeZoneIdentifier: "UTC"),
            in: context, calendar: calendar)

        var edited = plan
        edited.title = "Renamed Routine"
        edited.exercises[0].sets[0].targetReps = 8
        let newData = try ScheduledWorkoutStore.encode(edited, customRoutineID: routineID)
        let updatedIDs = try ScheduledWorkoutStore.updateSchedules(
            matchingRoutineID: routineID,
            legacyTitle: "Old Routine",
            title: "Renamed Routine",
            payloadData: newData,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            in: context)

        #expect(Set(updatedIDs) == Set([created.id, legacy.id]))
        let rows = try context.fetch(FetchDescriptor<ScheduledWorkout>())
        #expect(rows.count == 3)
        let updatedCreated = try #require(rows.first { $0.id == created.id })
        #expect(updatedCreated.title == "Renamed Routine")
        #expect(updatedCreated.scheduledDate == start)
        #expect(updatedCreated.durationMinutes == 45)
        #expect(updatedCreated.repeatWeekdays == [1, 3])
        #expect(try ScheduledWorkoutStore.decode(
            updatedCreated.payloadData, version: updatedCreated.payloadVersion)
            .exercises[0].sets[0].targetReps == 8)
        let updatedLegacy = try #require(rows.first { $0.id == legacy.id })
        #expect(updatedLegacy.title == "Renamed Routine")
        let untouched = try #require(rows.first { $0.id == unrelated.id })
        #expect(untouched.title == "Other")
    }
    #endif
}
