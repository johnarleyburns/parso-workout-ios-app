import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Phase 4 of routine/schedule separation: editing a routine asks explicitly
/// whether its existing scheduled instances should receive the new title and
/// workout, keeping propagation opt-in and preserving occurrence exceptions.
struct RoutineSchedulePhase4Tests {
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

    // MARK: - Propagation policy

    @Test func propagationPolicyPromptsOnlyWhenScheduledInstancesExist() throws {
        #expect(RoutineSchedulePropagationPolicy.request(forScheduledInstanceCount: 0) == nil)
        let request = try #require(
            RoutineSchedulePropagationPolicy.request(forScheduledInstanceCount: 2))
        #expect(request.scheduledInstanceCount == 2)
        #expect(request.requiresPrompt)
        #expect(!RoutineSchedulePropagationPolicy.shouldUpdateSchedules(for: .keepExisting))
        #expect(RoutineSchedulePropagationPolicy.shouldUpdateSchedules(
            for: .updateScheduledInstances))
    }

    // MARK: - Editor wiring

    @Test func routineEditorsAskBeforePropagatingScheduleUpdates() throws {
        let editor = try source(
            "Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift")
        #expect(editor.contains("pendingSchedulePropagation"))
        #expect(editor.contains(".routineSchedulePropagationPrompt($pendingSchedulePropagation)"))
        let schedule = try source(
            "Cadence/Cadence/Features/Train/CustomRoutineEditorView+Schedule.swift")
        #expect(schedule.contains("startRoutineSaveFlow"))
        #expect(schedule.contains("existingScheduledInstanceCount"))
        #expect(schedule.contains("RoutineSchedulePropagationPolicy.request"))
        #expect(schedule.contains("if propagatingSchedule"))
        #expect(schedule.contains("syncExistingSchedule"))
        #expect(schedule.contains("ScheduledWorkoutStore.updateSchedules"))

        let yoga = try source(
            "Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift")
        #expect(yoga.contains("pendingSchedulePropagation"))
        #expect(yoga.contains(".routineSchedulePropagationPrompt($pendingSchedulePropagation)"))
        #expect(yoga.contains("RoutineSchedulePropagationPolicy.request"))
        #expect(yoga.contains("updateScheduledInstances"))
        #expect(yoga.contains("ScheduledWorkoutStore.updateSchedules"))

        let prompt = try source(
            "Cadence/Cadence/Features/Shared/RoutineSchedulePropagationPrompt.swift")
        #expect(prompt.contains("Update scheduled instances?"))
        #expect(prompt.contains("Update Scheduled Workouts"))
        #expect(prompt.contains("Keep Existing"))
        #expect(prompt.contains(".updateScheduledInstances"))
        #expect(prompt.contains(".keepExisting"))
    }

    @Test func propagationPromptIsLocalizedInEveryPhoneLocale() throws {
        let data = try Data(contentsOf: root().appendingPathComponent(
            "Cadence/Cadence/Localizable.xcstrings"))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(object["strings"] as? [String: Any])
        let keys = [
            "Update scheduled instances?",
            "Update Scheduled Workouts",
            "Keep Existing",
            "This routine has scheduled workouts on your calendar. Update them with the new title and exercises? Dates, repeats, and individual skipped or moved days are kept.",
        ]
        for key in keys {
            let entry = try #require(strings[key] as? [String: Any], "missing key \(key)")
            let locales = try #require(entry["localizations"] as? [String: Any])
            for locale in ["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"] {
                let localization = try #require(
                    locales[locale] as? [String: Any], "\(key) missing \(locale)")
                let unit = try #require(localization["stringUnit"] as? [String: Any])
                let value = try #require(unit["value"] as? String)
                #expect(!value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    // MARK: - Store matching

    #if canImport(SwiftData)
    @MainActor
    @Test func scheduledInstanceCountMatchesIdentityLegacyAndVisibleRows() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let routineID = UUID()
        let legacyPlanID = UUID()
        let start = date(2026, 12, 14, 18)
        let payloadData = try ScheduledWorkoutStore.encode(
            strengthPlan, customRoutineID: routineID)
        let identity = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Push Day",
                payloadData: payloadData,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: start,
                durationMinutes: 45,
                timeZoneIdentifier: "UTC"),
            in: context, now: start.addingTimeInterval(-60), calendar: calendar)
        let legacyIDData = try ScheduledWorkoutStore.encode(
            strengthPlan, customRoutineID: legacyPlanID)
        let legacyIdentity = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Push Day",
                payloadData: legacyIDData,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: start.addingTimeInterval(86_400),
                durationMinutes: 45,
                timeZoneIdentifier: "UTC"),
            in: context, now: start.addingTimeInterval(-60), calendar: calendar)
        let legacyTitlePlan = EditablePlan(
            title: "Old Routine", warmupMinutes: 0, cooldownMinutes: 0,
            exercises: [EditableExercise(name: "Squat", sets: [
                EditableSet(targetReps: 5, targetWeight: 80),
            ], notes: "")])
        let legacyTitleData = try ScheduledWorkoutStore.encode(legacyTitlePlan)
        let legacyTitle = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Old Routine",
                payloadData: legacyTitleData,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: start.addingTimeInterval(172_800),
                durationMinutes: 45,
                timeZoneIdentifier: "UTC"),
            in: context, now: start.addingTimeInterval(-60), calendar: calendar)
        let completed = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Push Day",
                payloadData: payloadData,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: start.addingTimeInterval(-86_400),
                durationMinutes: 45,
                timeZoneIdentifier: "UTC"),
            in: context, now: start.addingTimeInterval(-90_000), calendar: calendar)
        #expect(try ScheduledWorkoutStore.markCompleted(
            recordID: completed.id, in: context,
            occurrenceDate: start.addingTimeInterval(-86_400),
            calendar: calendar))
        let unrelated = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Other",
                payloadData: legacyTitleData,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: start.addingTimeInterval(259_200),
                durationMinutes: 30,
                timeZoneIdentifier: "UTC"),
            in: context, now: start.addingTimeInterval(-60), calendar: calendar)

        let count = try ScheduledWorkoutStore.scheduledInstanceCount(
            matchingRoutineID: routineID,
            additionalRoutineIDs: [legacyPlanID],
            legacyTitle: "Old Routine",
            in: context)
        #expect(count == 3)
        #expect(count != 4)

        var renamed = strengthPlan
        renamed.title = "Renamed Push"
        let newData = try ScheduledWorkoutStore.encode(renamed, customRoutineID: routineID)
        let updated = try ScheduledWorkoutStore.updateSchedules(
            matchingRoutineID: routineID,
            additionalRoutineIDs: [legacyPlanID],
            legacyTitle: "Old Routine",
            title: "Renamed Push",
            payloadData: newData,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            in: context)
        #expect(updated.count == count)
        #expect(identity.title == "Renamed Push")
        #expect(legacyIdentity.title == "Renamed Push")
        #expect(legacyTitle.title == "Renamed Push")
        #expect(completed.title == "Push Day")
        #expect(unrelated.title == "Other")
    }

    @MainActor
    @Test func routineEditCanKeepExistingSchedulesWithoutRewritingThem() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let routineID = UUID()
        let start = date(2026, 12, 14, 18)
        let originalData = try ScheduledWorkoutStore.encode(
            strengthPlan, customRoutineID: routineID)
        let row = try ScheduledWorkoutStore.create(
            ScheduledWorkoutDraft(
                title: "Push Day",
                payloadData: originalData,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                scheduledDate: start,
                durationMinutes: 45,
                repeatWeekdays: [1, 3],
                timeZoneIdentifier: "UTC"),
            in: context, now: start.addingTimeInterval(-60), calendar: calendar)
        #expect(try ScheduledWorkoutStore.skipOccurrence(
            recordID: row.id, occurrenceDayKey: "2026-12-16", in: context,
            now: date(2026, 12, 15, 12)))

        // Preflight counts the instance without changing the schedule.
        let count = try ScheduledWorkoutStore.scheduledInstanceCount(
            matchingRoutineID: routineID, in: context)
        #expect(count == 1)
        #expect(row.title == "Push Day")

        // A later explicit opt-in still preserves the skipped occurrence.
        var renamed = strengthPlan
        renamed.title = "Renamed Push"
        let newData = try ScheduledWorkoutStore.encode(renamed, customRoutineID: routineID)
        let updated = try ScheduledWorkoutStore.updateSchedules(
            matchingRoutineID: routineID,
            legacyTitle: nil,
            title: "Renamed Push",
            payloadData: newData,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            in: context)
        #expect(updated == [row.id])
        #expect(row.title == "Renamed Push")
        let skipped = try #require(row.occurrenceOverrides.first {
            $0.occurrenceDayKey == "2026-12-16"
        })
        #expect(skipped.status == .skipped)
    }
    #endif
}
