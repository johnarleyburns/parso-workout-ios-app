import Foundation
import Testing

/// Source-level contracts for the routine-overview UI (there is no UI-test
/// suite). The expansion behavior itself is covered by
/// `YogaAsanaExpansionTests`; this locks the visible controls and wiring.
struct YogaOverviewLayoutGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func routineOverviewWiresInfoExpansionAndExpandAll() throws {
        let detail = try source("Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift")
        #expect(detail.contains("YogaPosesSectionHeader"))
        #expect(detail.contains("YogaAsanaRow"))
        #expect(detail.contains("YogaPoseInfoView(step: step"))
        #expect(detail.contains("poseInfoStep = step"))

        let row = try source("Cadence/Cadence/Features/Yoga/YogaAsanaRow.swift")
        #expect(row.contains("yoga.toggleAllPoses"))
        #expect(row.contains("yoga.pose.row."))
        #expect(row.contains("yoga.pose.info."))
        #expect(row.contains("Asana details"))
        #expect(row.contains("YogaPhotoView(media: step.pose.media"))
    }

    @Test func collapsedAsanasDoNotRenderPhotos() throws {
        let row = try source("Cadence/Cadence/Features/Yoga/YogaAsanaRow.swift")
        let photo = try #require(row.range(of: "YogaPhotoView(media: step.pose.media"))
        let expandedGuard = try #require(row.range(of: "if isExpanded", options: .backwards))
        #expect(expandedGuard.lowerBound < photo.lowerBound)
    }

    @Test func posePickerExpandsTheAsanaPhotoLikeExerciseFind() throws {
        let picker = try source("Cadence/Cadence/Features/Yoga/YogaPosePickerView.swift")
        #expect(picker.contains("YogaPoseBrowserRow("))
        #expect(picker.contains("RowExpansion<String>"))
        #expect(picker.contains("onToggle"))

        let row = try source("Cadence/Cadence/Features/Yoga/YogaPoseBrowserRow.swift")
        #expect(row.contains("YogaPhotoView(media: pose.media"))
        #expect(row.contains("if isExpanded"))
        #expect(row.contains("if hasPhoto"))
        #expect(row.contains("text.instructions"))
    }
}
