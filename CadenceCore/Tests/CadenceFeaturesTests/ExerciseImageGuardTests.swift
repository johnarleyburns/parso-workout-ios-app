import Foundation
import Testing

/// Focused source guards for the leading-photo and expanded-card redesign.
/// Behavioral layout/cache contracts live in `ExerciseImageAndCardLayoutTests`;
/// these guards ensure the shipped views actually consume the shared components
/// and never reintroduce synchronous image reads in SwiftUI body evaluation.
struct ExerciseImageGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func noSynchronousImageDecodeOrFileReadInExerciseImageViews() throws {
        for path in [
            "Cadence/Cadence/Features/Train/ExercisePhotoRow.swift",
            "Cadence/Cadence/Features/Train/ExerciseDetailView.swift"
        ] {
            let text = try source(path)
            #expect(!text.contains("UIImage(contentsOfFile:"), "\(path) reads image files synchronously")
            #expect(!text.contains("UIImage(data:"), "\(path) decodes image data in the view path")
            #expect(!text.contains("UIImage.init(data:"), "\(path) decodes image data in the view path")
        }
        let pipeline = try source("Cadence/Cadence/Shared/ExerciseImagePipeline.swift")
        #expect(pipeline.contains("CGImageSourceCreateThumbnailAtIndex"))
        #expect(pipeline.contains("kCGImageSourceCreateThumbnailWithTransform"))
        #expect(pipeline.contains("kCGImageSourceShouldCacheImmediately"))
        #expect(pipeline.contains("ModelContext(container)"))
        #expect(pipeline.contains("NSCache"))
        #expect(pipeline.contains("didReceiveMemoryWarningNotification"))
        #expect(pipeline.contains("Task.detached"))
        #expect(pipeline.contains("actor ExerciseImageDecoder"))
        #expect(pipeline.contains("ExerciseImageDecoder.shared.decode"))
    }

    @Test func everyRequiredSurfaceUsesTheSharedLeadingThumbnail() throws {
        let compact = try source("Cadence/Cadence/Features/Home/CompactExerciseRow.swift")
        #expect(!compact.contains("ExerciseThumbnail("))
        #expect(!compact.contains("exerciseInfo"))
        let plan = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Editing.swift")
        #expect(plan.contains("CompactExerciseRow("))
        let header = try source("Cadence/Cadence/Features/Train/ExerciseCardView+Header.swift")
        #expect(header.contains("ExerciseThumbnail("))
        #expect(header.contains("!isExpanded"))
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        #expect(card.contains("ExercisePhotoRow("))
        let planned = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(planned.contains("ExerciseThumbnail("))
        let planSection = try source("Cadence/Cadence/Features/Home/WorkoutPlanExerciseSection.swift")
        #expect(planSection.contains("ExerciseThumbnail("))
        let expansion = try source("Cadence/Cadence/Features/Shared/ExercisePhotoExpansionRow.swift")
        #expect(expansion.contains("ExerciseThumbnail("))
        let swap = try source("Cadence/Cadence/Features/Train/ExerciseSwapView.swift")
        #expect(!swap.contains("ExerciseThumbnail("))
    }

    @Test func expandedCardPutsPhotosAndMusclesBeforePriorResultAndSets() throws {
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        let header = try #require(card.range(of: "headerRow"))
        let photos = try #require(card.range(of: "ExercisePhotoRow("))
        let muscles = try #require(card.range(of: "ExerciseMuscleCoverageMiniView("))
        let prior = try #require(card.range(of: "contextLines"))
        let sets = try #require(card.range(of: "setColumnHeader"))
        let actions = try #require(card.range(of: "actionButtons"))
        #expect(header.lowerBound < photos.lowerBound)
        #expect(photos.lowerBound < muscles.lowerBound)
        #expect(muscles.lowerBound < prior.lowerBound)
        #expect(prior.lowerBound < sets.lowerBound)
        #expect(sets.lowerBound < actions.lowerBound)
    }

    @Test func expandedMusclePanelShowsPrimaryAndSupportingRoles() throws {
        let diagram = try source("Cadence/Cadence/Features/Shared/MuscleCoverageDiagram.swift")
        #expect(diagram.contains("Primary"))
        #expect(diagram.contains("Supporting"))
        #expect(diagram.contains("placesLegendBelow"))
        let card = try source("Cadence/Cadence/Features/Train/ExerciseCardView.swift")
        #expect(card.contains("routineMuscleRoles"))
    }
}
