import Foundation
import Testing
@testable import CadenceCore

struct YogaLibraryPresentationTests {
    @Test func poseIndexFiltersPreLocalizedNamesWithoutResortingEachQuery() throws {
        let catalog = try YogaCatalogLoader.loadBundled()
        let index = YogaPoseSearchIndex(catalog: catalog, localeIdentifier: "en")
        #expect(index.entries.count == catalog.poses.count)
        let names = index.entries.map(\.displayName)
        #expect(names == names.sorted { $0.localizedStandardCompare($1) == .orderedAscending })

        let dog = index.poses(matching: "downward")
        #expect(dog.contains(where: { $0.id == "downward-facing-dog" }))
        #expect(dog.allSatisfy { pose in
            let text = pose.text(for: "en")
            return text.name.localizedCaseInsensitiveContains("downward")
                || pose.englishName.localizedCaseInsensitiveContains("downward")
                || pose.sanskritName.localizedCaseInsensitiveContains("downward")
                || pose.category.localizedCaseInsensitiveContains("downward")
        })
        #expect(index.poses(matching: "   ").count == catalog.poses.count)
    }

    @Test func libraryPresentationAddsCustomPosesAndDecodesSavedRoutinesOnce() throws {
        let catalog = try YogaCatalogLoader.loadBundled()
        let customID = UUID()
        let payload = CustomYogaRoutinePayload(
            title: "Morning Mobility",
            summary: "Short flow",
            level: "custom",
            steps: [
                CustomYogaRoutineStep(poseID: "mountain", holdSeconds: 45),
                CustomYogaRoutineStep(poseID: "downward-facing-dog", holdSeconds: 60),
            ])
        let input = YogaCustomRoutineInput(
            id: customID,
            name: payload.title,
            payloadData: try CustomYogaRoutineCodec.encode(payload),
            payloadVersion: CustomYogaRoutinePayload.currentVersion,
            updatedAt: Date(timeIntervalSince1970: 1_800_000_000))
        let poses = [YogaPose(id: "custom-pose-test", englishName: "Test Pose",
                              sanskritName: "", category: "custom",
                              defaultHoldSeconds: 20, media: nil,
                              text: ["en": YogaPoseText(name: "Test Pose", aliases: [],
                                                         instructions: "", cues: [],
                                                         modifications: [], avoidIf: [],
                                                         breathCue: "")],
                              locales: ["en"])]
        let presentation = YogaLibraryPresentation(catalog: catalog,
                                                   customPoses: poses,
                                                   customRoutines: [input],
                                                   localeIdentifier: "en")
        #expect(presentation.catalog.pose("custom-pose-test") != nil)
        #expect(presentation.customPlan(for: customID)?.steps.count == 2)
        #expect(presentation.customPlan(for: customID)?.title == "Morning Mobility")
        #expect(presentation.customPlans.first?.name == "Morning Mobility")
        #expect(presentation.filteredBuiltInPlans(matching: "hot 26").contains { $0.id == "hot-26" })
        #expect(presentation.builtInPlans.contains { $0.id == "hot-26-fast" })
    }
}
