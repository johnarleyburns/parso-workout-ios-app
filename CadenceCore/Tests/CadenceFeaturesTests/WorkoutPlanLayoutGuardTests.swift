import Foundation
import Testing

/// Structural guards for the one-line Workout Plan rows, the generated-for-you
/// header/reset control, and the always-expanded Why page.
struct WorkoutPlanLayoutGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func planHeaderOffersWhyAndResetAboveTheExercises() throws {
        let editor = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift")
        #expect(editor.contains("removeAllExercises()"))
        #expect(editor.contains("yourWorkoutHeader"))

        let editing = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(editing.contains("lastTimeText:"))

        let header = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
        #expect(header.contains("Workout generated for you"))
        #expect(header.contains("why?"))
        #expect(header.contains("Reset"))
        #expect(header.contains("lastTimeText(for exercise:"))
    }

    @Test func exerciseRowsCollapseToTheNameAndExpandToShowSetsAndHistory() throws {
        let row = try source("Cadence/Cadence/Features/Home/CompactExerciseRow.swift")
        #expect(row.contains("@State private var expanded"))
        #expect(row.contains("if expanded"))
        #expect(row.contains("expanded.toggle()"))
        #expect(row.contains("lastTimeText"))
        #expect(row.contains("Last time:"))
        #expect(row.contains("chevron.down"))
    }

    @Test func whyPageUsesAlwaysExpandedContentWithoutADisclosure() throws {
        let overflow = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Overflow.swift")
        #expect(overflow.contains("RecommendationRationaleContent"))
        #expect(!overflow.contains("RecommendationRationaleDisclosure"))

        let rationale = try source("Cadence/Cadence/Features/Home/RecommendationRationaleView.swift")
        #expect(rationale.contains("struct RecommendationRationaleContent"))
        #expect(rationale.contains("RecommendationRationaleContent(rationale:"))
    }
}
