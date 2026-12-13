#if canImport(SwiftData)
import Foundation
import Testing
import SwiftData
@testable import CadenceCore

/// JSON v8 must be a complete, lossless archive of the native store, not only
/// of the convenience session/cardio DTOs. This test deliberately seeds every
/// persisted entity and verifies a fresh-store round trip byte-for-byte at the
/// decoded row-payload level.
@MainActor
struct NativeDatabaseExportTests {
    @Test func everyNativeEntityRoundTripsWithoutLossOrDuplicateRows() throws {
        let source = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let date = Date(timeIntervalSince1970: 1_735_689_600)

        let person = Person(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                            name: "Partner", isArchived: true, updatedAt: date)
        let exercise = Exercise(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!,
                                name: "Cable Press", customPhotoData1: Data([0xA1]),
                                customPhotoData2: Data([0xA2]), updatedAt: date)
        let session = WorkoutSession(id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!,
                                     title: "Native archive", date: date, updatedAt: date)
        let set = SetEntry(id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!,
                           weight: 57, reps: 8, order: 0, completedAt: date,
                           updatedAt: date, session: session, exercise: exercise,
                           performedBy: person)
        session.sets = [set]
        session.setEntryRepOverridesJSON = #"{"owner":10}"#
        exercise.sets = [set]
        person.sets = [set]

        let template = SessionTemplate(id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!,
                                       name: "Template", updatedAt: date)
        let templateExercise = TemplateExercise(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000006")!,
            exerciseName: exercise.name, template: template)
        template.exercises = [templateExercise]

        let cardio = CardioWorkout(id: UUID(uuidString: "00000000-0000-0000-0000-000000000007")!,
                                   start: date, end: date.addingTimeInterval(600),
                                   updatedAt: date)
        let heartRate = HRSample(id: UUID(uuidString: "00000000-0000-0000-0000-000000000008")!,
                                 t: 15, bpm: 142, cardio: cardio)
        let route = RouteSample(id: UUID(uuidString: "00000000-0000-0000-0000-000000000009")!,
                                t: 15, lat: 41.88, lon: -87.63, elevation: 12, cardio: cardio)
        cardio.hrSamples = [heartRate]
        cardio.routeSamples = [route]

        let readiness = ReadinessEntry(id: UUID(uuidString: "00000000-0000-0000-0000-000000000010")!,
                                       updatedAt: date)
        let device = HRMDevice(id: UUID(uuidString: "00000000-0000-0000-0000-000000000011")!,
                               name: "Chest strap", updatedAt: date)
        let assessment = Assessment(id: UUID(uuidString: "00000000-0000-0000-0000-000000000012")!,
                                    date: date, value: 42, updatedAt: date)
        let plan = PersistedPlan(id: UUID(uuidString: "00000000-0000-0000-0000-000000000013")!,
                                 planData: Data([1, 2, 3]), updatedAt: date)
        let header = PersistedPlanHeader(id: UUID(uuidString: "00000000-0000-0000-0000-000000000014")!,
                                         title: "Plan", updatedAt: date)
        let week = PersistedPlanWeek(id: UUID(uuidString: "00000000-0000-0000-0000-000000000015")!,
                                     planID: plan.id)
        let day = PersistedPlanDay(id: UUID(uuidString: "00000000-0000-0000-0000-000000000016")!,
                                   weekID: week.id)
        let planSession = PersistedPlanSession(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000017")!, dayID: day.id,
            title: "Plan session")
        let item = PersistedPlanItem(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000018")!, sessionID: planSession.id,
            payloadData: Data([4, 5]))
        let planSet = PersistedPlanSet(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000019")!, itemID: item.id,
            payloadData: Data([6, 7]))
        let relationship = PersistedClientRelationship(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000020")!, displayName: "Client",
            updatedAt: date)
        let exclusion = ExerciseSuggestionExclusion(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000021")!,
            exerciseKey: "custom:cable-press", exerciseNameSnapshot: exercise.name,
            updatedAt: date)
        let scheduled = ScheduledWorkout(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000022")!,
            scheduledDate: date, scheduledDayKey: "2025-01-01", title: "Scheduled",
            updatedAt: date)
        let draft = PlanningDraft(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000023")!,
            title: "Draft", payloadData: Data([9]), updatedAt: date)
        let customRoutine = CustomRoutine(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000025")!,
            name: "Saved Routine", exerciseCount: 2, payloadData: Data([11]),
            updatedAt: date)
        let customYogaRoutine = CustomYogaRoutine(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000026")!,
            name: "Saved Yoga Routine", stepCount: 3, payloadData: Data([12]),
            updatedAt: date)
        let customYogaPose = CustomYogaPose(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000027")!,
            name: "Owner Pose", sanskritName: "Svayam", details: "A custom asana.",
            imageData: Data([13]), defaultHoldSeconds: 45, updatedAt: date)
        let mindfulness = MindfulnessSession(
            id: UUID(uuidString: "00000000-0000-0000-0000-000000000024")!,
            kind: .yoga, start: date, endedAt: date.addingTimeInterval(600),
            plannedDurationSeconds: 600, practiceSeconds: 600,
            routineID: "sunrise-salute", routineTitle: "Sunrise Salute",
            completedSteps: 4, totalSteps: 4, source: .watch, isLogged: true,
            updatedAt: date)

        let rows: [any PersistentModel] = [
            person, exercise, session, set, template, templateExercise, cardio, heartRate,
            route, readiness, device, assessment, plan, header, week, day, planSession, item,
            planSet, relationship, exclusion, scheduled, draft, customRoutine, customYogaRoutine,
            customYogaPose, mindfulness
        ]
        rows.forEach { source.insert($0) }
        try source.save()

        let original = try NativeDatabaseExport.build(from: source)
        #expect(original.entityNamesPresent == Set(ExportNativeDatabase.entityNames))
        #expect(original.records.count == ExportNativeDatabase.entityNames.count)

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(ExportNativeDatabase.self, from: encoded)
        let destination = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        #expect(try NativeDatabaseExport.merge(decoded, in: destination) == original.records.count)
        #expect(try NativeDatabaseExport.merge(decoded, in: destination) == 0,
                       "re-importing the same v8 archive must be idempotent")
        #expect(try destination.fetch(FetchDescriptor<Person>()).first?.isArchived == true,
                "the partner archive flag must survive the copy")

        let roundTripped = try NativeDatabaseExport.build(from: destination)
        let expected = sorted(original.records)
        let actual = sorted(roundTripped.records)
        #expect(expected.count == actual.count)
        for (lhs, rhs) in zip(expected, actual) {
            #expect(lhs.entity == rhs.entity)
            #expect(lhs.id == rhs.id)
            #expect(lhs.updatedAt == rhs.updatedAt)
            #expect(canonicalJSON(lhs.payload) == canonicalJSON(rhs.payload),
                           "native payload changed for \(lhs.entity)")
        }
    }

    private func sorted(_ records: [ExportNativeRecord]) -> [ExportNativeRecord] {
        records.sorted {
            if $0.entity != $1.entity { return $0.entity < $1.entity }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    private func canonicalJSON(_ data: Data) -> AnyHashable {
        guard let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
              let canonical = try? JSONSerialization.data(withJSONObject: object,
                                                           options: [.sortedKeys, .fragmentsAllowed]) else {
            return AnyHashable(data)
        }
        return AnyHashable(canonical)
    }
}
#endif
