import Foundation
import Testing
import CadencePhoneFeatures

@Suite("Row expansion")
struct RowExpansionTests {
    @Test func genericIDsToggleIndependently() {
        var expansion = RowExpansion<String>()
        expansion.toggle("bench")

        #expect(expansion.isExpanded("bench"))
        #expect(!expansion.isExpanded("squat"))

        expansion.toggle("bench")
        #expect(!expansion.isExpanded("bench"))
    }

    @Test func expandAllAndCollapseAllWorkForAnyHashableID() {
        var expansion = RowExpansion<String>()
        let ids = ["bench", "squat", "row"]

        expansion.expandAll(ids)
        #expect(expansion.isAllExpanded(ids))
        #expect(expansion.expandedIDs == Set(ids))

        expansion.toggle("squat")
        #expect(!expansion.isAllExpanded(ids))

        expansion.collapseAll()
        #expect(expansion.expandedIDs.isEmpty)
    }

    @Test func emptyListNeverReadsAsAllExpanded() {
        var expansion = RowExpansion<String>()
        expansion.expandAll([])
        #expect(!expansion.isAllExpanded([]))
    }
}

@Suite("Exercise photo expansion surfaces")
struct ExercisePhotoExpansionSurfaceTests {
    @Test func routineRowsUsePlainDisclosuresAndPickerYogaKeepPhotoExpansion() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()

        let routine = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Library/RoutineDetailView.swift"), encoding: .utf8)
        #expect(!routine.contains("ExercisePhotoExpansionRow("))
        #expect(!routine.contains("routine.toggleAllPhotos"))
        #expect(routine.contains("routine.exercise.toggle."))
        #expect(routine.contains("routine.exercise.showDetails."))

        let picker = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Train/ExercisePickerView+Equipment.swift"), encoding: .utf8)
        #expect(picker.contains("ExpandAllControl("))
        #expect(picker.contains("picker.toggleAllPhotos"))
        #expect(picker.contains("find.allExercises.toggleAllPhotos"))

        let controls = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Train/ExercisePickerView+Controls.swift"), encoding: .utf8)
        #expect(controls.contains("ExercisePhotoExpansionRow("))

        let yoga = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Yoga/YogaAsanaRow.swift"), encoding: .utf8)
        #expect(yoga.contains("ExpandAllControl("))
        #expect(yoga.contains("yoga.toggleAllPoses"))
    }

    @Test func exercisePhotoCellsCannotWidenTheRowWhenExpanded() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let photo = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Train/ExercisePhotoRow.swift"), encoding: .utf8)
        // The row's width must come from a flexible clear cell, with the image
        // in an overlay. A scaledToFill image directly in the layout reports its
        // intrinsic aspect width and can make the whole screen look zoomed.
        #expect(photo.contains("Color.clear"))
        #expect(photo.contains(".overlay"))
        #expect(photo.contains(".clipped()"))
    }
}
