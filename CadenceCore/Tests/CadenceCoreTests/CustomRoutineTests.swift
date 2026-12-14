import Foundation
import Testing
import CadenceCore
#if canImport(SwiftData)
import SwiftData
#endif

@Suite("Custom routines")
struct CustomRoutineTests {
    private let items = [
        PlanItem(id: 0, movement: "Back Squat", reps: 5, targetSets: 5, note: "Brace"),
        PlanItem(id: 1, movement: "Bench Press", reps: 5, targetSets: 5,
                 loadPercentage: 75)
    ]

    @Test func factoryCreatesANewUserOwnedPlanAndReindexesItems() {
        let plan = CustomRoutineFactory.makePlan(
            name: "  My Strength Day  ", items: items, repLadder: [12, 10, 8])

        #expect(plan.id.hasPrefix(CustomRoutineFactory.planIDPrefix))
        #expect(plan.name == "My Strength Day")
        #expect(plan.source == .user)
        #expect(plan.items.map(\.id) == [0, 1])
        #expect(plan.items.map(\.movement) == ["Back Squat", "Bench Press"])
        #expect(plan.items[1].loadPercentage == 75)
        #expect(plan.items[0].note == "Brace")
        #expect(plan.repLadder == [12, 10, 8])
    }

    @Test func oldPlansAndBackupsWithoutARepLadderStillDecode() throws {
        let plan = CustomRoutineFactory.makePlan(
            name: "Legacy", items: items, repLadder: [5, 5, 5])
        let encoded = try JSONEncoder().encode(plan)
        var object = try #require(
            JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "repLadder")
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoded = try JSONDecoder().decode(WorkoutPlan.self, from: legacy)
        #expect(decoded.repLadder == nil)
        #expect(decoded.items == plan.items)
    }

    @Test func copyingARoutineNeverChangesTheSourcePlan() {
        let source = WorkoutPlan(
            id: "preset-source", name: "Source", source: .strengthPreset,
            scheme: .strength, items: items, notes: "Original notes",
            flexibleScheme: true, repLadder: [8, 6, 4])

        let copy = CustomRoutineFactory.copy(source, name: "Copy of Source")

        #expect(copy.id != source.id)
        #expect(copy.id.hasPrefix(CustomRoutineFactory.planIDPrefix))
        #expect(copy.name == "Copy of Source")
        #expect(copy.source == .user)
        #expect(copy.items == source.items)
        #expect(copy.notes == source.notes)
        #expect(copy.flexibleScheme == source.flexibleScheme)
        #expect(copy.repLadder == [8, 6, 4])
        #expect(source.name == "Source")
        #expect(source.id == "preset-source")
        #expect(source.items == items)
    }

    @Test func codecRoundTripsTheCompletePrescription() throws {
        let plan = CustomRoutineFactory.makePlan(
            name: "Percent Day", items: items, flexibleScheme: true, notes: "Ramp",
            repLadder: [8, 6, 4])
        let data = try CustomRoutineCodec.encode(plan)

        let decoded = try CustomRoutineCodec.decode(
            data, version: CustomRoutinePayload.currentVersion)

        #expect(decoded == plan)
        #expect(decoded.repLadder == [8, 6, 4])
    }

    @Test func codecRejectsAnUnknownPayloadVersion() {
        #expect(throws: CustomRoutineCodecError.unsupportedVersion(99)) {
            try CustomRoutineCodec.decode(Data(), version: 99)
        }
    }

    #if canImport(SwiftData)
    @Test func customRoutineIsInTheActiveAndLegacySyncSchemas() {
        #expect(CadenceStore.schema.entities.contains { $0.name == "CustomRoutine" })
        #expect(CadenceStore.syncSchema.entities.contains { $0.name == "CustomRoutine" })
    }

    @Test @MainActor func storePersistsFetchesAndDecodesARoutine() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let plan = CustomRoutineFactory.makePlan(name: "Saved Routine", items: items)

        let row = try CustomRoutineStore.create(plan, in: context)
        let all = try CustomRoutineStore.all(in: context)

        #expect(all.map(\.id) == [row.id])
        #expect(row.name == "Saved Routine")
        #expect(row.exerciseCount == 2)
        #expect(try CustomRoutineStore.plan(for: row) == plan)
    }

    @Test @MainActor func storeDoesNotRewriteAnExistingRoutineWhenCopying() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let original = CustomRoutineFactory.makePlan(name: "Original", items: items)
        let originalRow = try CustomRoutineStore.create(original, in: context)

        let copied = CustomRoutineFactory.copy(original, name: "Copy")
        let copiedRow = try CustomRoutineStore.create(copied, in: context)

        #expect(copiedRow.id != originalRow.id)
        #expect(try CustomRoutineStore.plan(for: originalRow) == original)
        #expect(try CustomRoutineStore.plan(for: copiedRow) == copied)
        #expect(try CustomRoutineStore.all(in: context).count == 2)
    }

    @Test @MainActor func storeUpdatesTheOwnersRoutineInPlaceAndSoftDeletesIt() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let original = CustomRoutineFactory.makePlan(name: "Original", items: items)
        let row = try CustomRoutineStore.create(original, in: context)

        let edited = CustomRoutineFactory.makePlan(
            name: "Edited", items: [PlanItem(id: 0, movement: "Back Squat", reps: 3,
                                             targetSets: 3)])
        try CustomRoutineStore.update(row, with: edited, in: context)

        #expect(try CustomRoutineStore.all(in: context).map(\.id) == [row.id])
        #expect(row.name == "Edited")
        #expect(row.exerciseCount == 1)
        #expect(try CustomRoutineStore.plan(for: row) == edited)

        try CustomRoutineStore.softDelete(row, in: context)
        #expect(try CustomRoutineStore.all(in: context).isEmpty)
        #expect(row.deletedAt != nil)
        #expect(try CustomRoutineStore.plan(for: row) == edited,
                "soft delete must preserve the full plan")

        try CustomRoutineStore.restore(row, in: context)
        #expect(try CustomRoutineStore.all(in: context).map(\.id) == [row.id])
        #expect(row.deletedAt == nil)
    }
    #endif
}
