import Foundation
import Testing
import CadenceCore
#if canImport(SwiftData)
import SwiftData
#endif

@Suite("Custom yoga routines")
struct CustomYogaRoutineTests {
    private let pose = YogaPose(
        id: "pose-test",
        englishName: "Test Pose",
        sanskritName: "Testasana",
        category: "standing",
        defaultHoldSeconds: 30,
        media: nil,
        text: ["en": YogaPoseText(name: "Test Pose", aliases: [], instructions: "",
                                   cues: [], modifications: [], avoidIf: [], breathCue: "")],
        locales: ["en"])

    private var catalog: YogaCatalog {
        YogaCatalog(poses: [pose.id: pose], routines: [], locales: ["en"],
                    defaultLocale: "en", schemaVersion: "0.1.0",
                    releaseStatus: "preview")
    }

    private var payload: CustomYogaRoutinePayload {
        CustomYogaRoutinePayload(
            title: "  Morning Flow  ",
            summary: "A short flow",
            level: "custom",
            steps: [
                CustomYogaRoutineStep(
                    id: UUID(uuidString: "00000000-0000-0000-0000-0000000000B1")!,
                    poseID: pose.id, holdSeconds: 45),
                CustomYogaRoutineStep(
                    id: UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!,
                    poseID: "removed-pose", holdSeconds: 20)
            ])
    }

    @Test func codecRoundTripsTheWholePayload() throws {
        let data = try CustomYogaRoutineCodec.encode(payload)
        let decoded = try CustomYogaRoutineCodec.decode(
            data, version: CustomYogaRoutinePayload.currentVersion)
        #expect(decoded == payload)
    }

    @Test func codecRejectsAnUnknownPayloadVersion() {
        #expect(throws: CustomYogaRoutineCodecError.unsupportedVersion(99)) {
            try CustomYogaRoutineCodec.decode(Data(), version: 99)
        }
    }

    @Test func planResolvesPosesAndSkipsRemovedCatalogEntriesWithoutChangingThePayload() {
        let id = UUID(uuidString: "00000000-0000-0000-0000-0000000000AA")!
        let plan = CustomYogaRoutineFactory.plan(id: id, payload: payload, catalog: catalog)

        #expect(plan.id == CustomYogaRoutineFactory.planIDPrefix + id.uuidString.lowercased())
        #expect(plan.title == "Morning Flow")
        #expect(plan.summary == "A short flow")
        #expect(plan.steps.map(\.pose.id) == [pose.id])
        #expect(plan.steps.map(\.holdSeconds) == [45])
        #expect(plan.plannedDurationSeconds == 45)
        #expect(payload.steps.count == 2, "a missing catalog pose must stay in the saved payload")
    }

    @Test func copyingABuiltInRoutineUsesItsOwnPayload() {
        let source = YogaRoutinePlan(
            id: "built-in",
            title: "Built In",
            summary: "Source summary",
            level: "beginner",
            steps: [YogaRoutinePlan.Step(id: 0, pose: pose, holdSeconds: 30,
                                         side: "left", cue: "Breathe",
                                         section: "warmup")])

        let copy = CustomYogaRoutineFactory.copy(source, title: "My Copy")

        #expect(copy.title == "My Copy")
        #expect(copy.summary == "Source summary")
        #expect(copy.level == "beginner")
        #expect(copy.steps.map(\.poseID) == [pose.id])
        #expect(copy.steps.map(\.side) == ["left"])
        #expect(source.title == "Built In")
    }

    #if canImport(SwiftData)
    @Test func customYogaRoutineIsInTheActiveAndLegacySyncSchemas() {
        #expect(CadenceStore.schema.entities.contains { $0.name == "CustomYogaRoutine" })
        #expect(CadenceStore.syncSchema.entities.contains { $0.name == "CustomYogaRoutine" })
        #expect(ExportNativeDatabase.entityNames.contains("CustomYogaRoutine"))
    }

    @Test func customYogaPoseIsInTheSchemasAndArchiveAndMergesIntoTheCatalog() {
        #expect(CadenceStore.schema.entities.contains { $0.name == "CustomYogaPose" })
        #expect(CadenceStore.syncSchema.entities.contains { $0.name == "CustomYogaPose" })
        #expect(ExportNativeDatabase.entityNames.contains("CustomYogaPose"))

        let row = CustomYogaPose(name: "Owner Pose", sanskritName: "Svayam",
                                 details: "Cues", imageData: Data([1, 2, 3]),
                                 defaultHoldSeconds: 45)
        let merged = catalog.adding(customPoses: [row.yogaPose])
        let saved = merged.pose(CustomYogaPose.idPrefix + row.id.uuidString.lowercased())
        #expect(saved?.sanskritName == "Svayam")
        #expect(saved?.text(for: "en").instructions == "Cues")
        #expect(saved?.media?.data == Data([1, 2, 3]))
    }

    @Test @MainActor func customYogaPoseStorePreservesSoftDeletedRows() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let row = try CustomYogaPoseStore.create(name: "Owner Pose", details: "Cues",
                                                 imageData: Data([9]), in: context)
        #expect(try CustomYogaPoseStore.all(in: context).map(\.id) == [row.id])
        try CustomYogaPoseStore.softDelete(row, in: context)
        #expect(try CustomYogaPoseStore.all(in: context).isEmpty)
        #expect(row.deletedAt != nil)
        #expect(row.imageData == Data([9]))
        try CustomYogaPoseStore.restore(row, in: context)
        #expect(try CustomYogaPoseStore.all(in: context).map(\.id) == [row.id])
    }

    @Test @MainActor func storeCreatesUpdatesSoftDeletesAndRestores() throws {
        let context = ModelContext(try CadenceStore.makeModelContainer(inMemory: true))
        let row = try CustomYogaRoutineStore.create(payload, in: context)

        #expect(try CustomYogaRoutineStore.all(in: context).map(\.id) == [row.id])
        #expect(try CustomYogaRoutineStore.payload(for: row) == payload)

        var edited = payload
        edited.title = "Evening Flow"
        edited.steps = [CustomYogaRoutineStep(poseID: pose.id, holdSeconds: 60)]
        try CustomYogaRoutineStore.update(row, with: edited, in: context)

        #expect(row.name == "Evening Flow")
        #expect(row.stepCount == 1)
        #expect(try CustomYogaRoutineStore.payload(for: row) == edited)

        try CustomYogaRoutineStore.softDelete(row, in: context)
        #expect(try CustomYogaRoutineStore.all(in: context).isEmpty)
        #expect(row.deletedAt != nil)
        #expect(try CustomYogaRoutineStore.payload(for: row) == edited,
                "soft delete must preserve the complete payload")

        try CustomYogaRoutineStore.restore(row, in: context)
        #expect(try CustomYogaRoutineStore.all(in: context).map(\.id) == [row.id])
        #expect(row.deletedAt == nil)
    }
    #endif
}
