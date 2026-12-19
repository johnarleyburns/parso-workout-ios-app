import Foundation
import Testing

/// Source-level contracts for the follow-up phone polish batch: full routine
/// recommendation presentation, exercise muscle diagram placement, and Find
/// Poses expansion/info behavior.
struct FollowUpPhonePolishGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func exerciseDetailShowsMuscleDiagramBeneathPhotos() throws {
        let detail = try source("Cadence/Cadence/Features/Train/ExerciseDetailView.swift")
        let photos = try #require(detail.range(of: "imageRow"))
        let diagram = try #require(detail.range(of: "MuscleCoverageDiagram("))
        #expect(photos.lowerBound < diagram.lowerBound)
        #expect(detail.contains("direct: Set(exercise.directMuscles)"))
        #expect(detail.contains("indirect: Set(exercise.indirectMuscles)"))
        #expect(detail.contains("exercise.muscleDiagram"))
        let diagramView = try source("Cadence/Cadence/Features/Shared/MuscleCoverageDiagram.swift")
        // v3 resolves the cached coverage plan first and passes the front/back
        // plans to the panel builder.
        #expect(diagramView.contains("panel(plan.front)"))
        #expect(diagramView.contains("panel(plan.back)"))
    }

    @Test func findPosesExpandsOnlyImagesAndUsesInfoButtonForText() throws {
        let row = try source("Cadence/Cadence/Features/Yoga/YogaPoseBrowserRow.swift")
        #expect(row.contains("if isExpanded, hasPhoto"))
        #expect(!row.contains("text.instructions"))
        #expect(row.contains("if let onInfo"))
        #expect(row.contains("info.circle"))
        #expect(row.contains(".info."))

        let yoga = try source("Cadence/Cadence/Features/Train/ExercisePickerView+Yoga.swift")
        #expect(yoga.contains("onInfo: { yogaPoseInfo = pose }"))
        #expect(yoga.contains("findYogaPhotoPoses"))
        #expect(yoga.contains("findYogaPhotoPoses.map(\\.id)"))
        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(picker.contains("var yogaPoseInfo: YogaPose?"))
        #expect(picker.contains("YogaPoseInfoView(pose: pose, locale: locale)"))
        let info = try source("Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift")
        #expect(info.contains("init(pose: YogaPose, locale: Locale)"))
    }
}
