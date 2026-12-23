import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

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

    @Test func everyBundledRoutineHasItsOwnResolvablePractitionerPhoto() throws {
        let catalog = try YogaCatalogLoader.loadBundled()
        #expect(catalog.routines.count == 8)
        var files = Set<String>()
        for routine in catalog.routines {
            let media = try #require(routine.media, "\(routine.id) is missing routine media")
            #expect(files.insert(media.file).inserted,
                    "\(routine.id) must not reuse another routine's photo")
            let url = try #require(YogaMediaAccess.url(forMediaFile: media.file),
                                   "\(routine.id) photo is missing from the bundle: \(media.file)")
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            #expect((values.fileSize ?? 0) > 1_000, "\(routine.id) photo is empty")
            let plan = YogaRoutinePlan(routine: routine, catalog: catalog, locale: "en")
            #expect(plan.coverMedia?.mediaID == media.mediaID)
        }
    }

    @Test func routineSurfacesPreferRoutineMediaBeforeFirstPoseMedia() throws {
        let detail = try source("Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift")
        #expect(detail.contains("plan.media ?? plan.steps.first?.pose.media"))
        let info = try source("Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift")
        #expect(info.contains("plan.media ?? plan.steps.first?.pose.media"))
        let row = try source("Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift")
        #expect(!row.contains("plan.media ?? plan.steps.first?.pose.media"),
                "routine list rows are text-only; no cover photo decode")
        #expect(!row.contains("YogaPhotoView"))
        let summaryStart = try #require(row.range(of: "struct YogaRoutineSummaryRow"))
        let summary = String(row[summaryStart.lowerBound...])
        #expect(!summary.contains("chevron.right"), "NavigationLink already draws one chevron")
    }

    @Test func posePickerExpandsTheAsanaPhotoLikeExerciseFind() throws {
        let picker = try source("Cadence/Cadence/Features/Yoga/YogaPosePickerView.swift")
        #expect(picker.contains("YogaPoseBrowserRow("))
        #expect(picker.contains("RowExpansion<String>"))
        #expect(picker.contains("onToggle"))

        let row = try source("Cadence/Cadence/Features/Yoga/YogaPoseBrowserRow.swift")
        #expect(row.contains("YogaPhotoView(media: pose.media"))
        #expect(row.contains("if isExpanded, hasPhoto"))
        #expect(row.contains("if hasPhoto"))
        #expect(!row.contains("text.instructions"))
        #expect(row.contains("if let onInfo"))
        #expect(row.contains("Asana details"))
    }
}
