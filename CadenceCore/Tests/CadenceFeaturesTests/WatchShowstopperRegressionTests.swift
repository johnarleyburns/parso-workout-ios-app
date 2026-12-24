import Foundation
import Testing

/// Regression guards for the Watch showstoppers: back/dismiss on every screen,
/// the Review freeze, exercise detail step/photo copy, and phone-only source
/// links staying off Watch.
struct WatchShowstopperRegressionTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    private var watchDirectory: URL {
        root().appendingPathComponent("Cadence/Cadence Watch App Watch App")
    }

    @Test func compactScreenTitleProvidesAnAutomaticBackButton() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains("let showsBack: Bool"))
        #expect(chrome.contains("@Environment(\\.dismiss) private var dismiss"))
        #expect(chrome.contains("if showsBack"))
        #expect(chrome.contains("WatchBackButton(action: action)"))
        #expect(chrome.contains("action: { dismiss() }"))
        #expect(chrome.contains("navigationBarBackButtonHidden(true)"))
        #expect(chrome.contains("showsBack: Bool = true"))
        #expect(chrome.contains("func watchScreenTitleWithBack("))
    }

    @Test func everyWatchScreenTitleIsInScrollableContentWithoutFloatingDismiss() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(!chrome.contains("watch.bottomActions"))
        #expect(!chrome.contains("if showsFooter"))
        guard let enumerator = FileManager.default.enumerator(
            at: watchDirectory, includingPropertiesForKeys: nil) else {
            Issue.record("could not enumerate \(watchDirectory.path)")
            return
        }
        var titleCalls = 0
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let name = url.lastPathComponent
            if name.hasPrefix("WatchScreenshot") { continue }
            let text = try String(contentsOf: url, encoding: .utf8)
            guard text.contains(".watchScreenTitle") else { continue }
            for line in text.components(separatedBy: "\n") where line.contains(".watchScreenTitle(") {
                titleCalls += 1
                #expect(!line.contains("trailing:"), "\(name): Dismiss must not float in a title footer")
            }
        }
        #expect(titleCalls > 50)

        let about = try watch("WatchAboutView.swift")
        #expect(about.contains(".watchScreenTitle(\"About\", showsBack: !isTopLevel)"))
        #expect(about.contains("WatchBackButton"))
        let settings = try watch("WatchSettingsView.swift")
        #expect(settings.contains(".watchScreenTitle(\"Settings\")"))
        #expect(settings.contains("watchSettings.dismiss"))
        let extras = try watch("WatchExerciseExtrasViews.swift")
        #expect(extras.contains(".watchScreenTitle(\"Pinned note\")"))
        #expect(extras.contains("watchExercise.note.dismiss"))
        let info = try watch("WatchSuggestedExerciseInfoView.swift")
        #expect(info.contains(".watchScreenTitle("))
        #expect(info.contains("watchSuggestedExerciseInfo.dismiss"))
    }

    @Test func exerciseDetailShowsPhotosAndAllStepsWithoutStepCaptions() throws {
        let content = try watch("WatchExerciseDetailContent.swift")
        #expect(!content.contains("Self.stepLabel"))
        #expect(!content.contains("stepLabel("))
        #expect(!content.contains("1/\\(total)"))
        #expect(!content.contains("cue(from: steps"))
        #expect(!content.contains("free-exercise-db"))
        #expect(!content.contains("free-exercise-db++"))
        #expect(!content.contains("Exercise data"))
        #expect(content.contains("exercisePhoto(url, index: index)"))
        #expect(content.contains("ForEach(Array(steps.enumerated())"))

        let info = try watch("WatchSuggestedExerciseInfoView.swift")
        #expect(!info.contains("stepLabel"))
        #expect(!info.contains("free-exercise-db"))
        #expect(!info.contains("free-exercise-db++"))
        #expect(!info.contains("Exercise data"))
        #expect(!info.contains("exerciseRepoURL"))
        #expect(!info.contains("exerciseAnnotationRepoURL"))
        #expect(!info.contains("attribution"))
        #expect(info.contains("WatchExerciseDetailContent(exercise: exercise)"))

        let phone = try source("Cadence/Cadence/Features/Train/ExerciseDetailView+Sections.swift")
        #expect(phone.contains("free-exercise-db (source data and imagery)"))
        #expect(phone.contains("free-exercise-db++ (annotations)"))
    }

    @Test func routineReviewAndPreviewDoHeavyWorkOffMain() throws {
        let overview = try watch("WatchRoutineOverviewView.swift")
        #expect(overview.contains(".task(id: routine.id) { await loadMuscles() }"))
        #expect(overview.contains("private func loadMuscles() async"))
        #expect(overview.contains("Task.detached"))
        #expect(overview.contains("ModelContext(container)"))

        let preview = try watch("WatchStrengthPreview.swift")
        #expect(!preview.contains("[String: Exercise]"))
        #expect(preview.contains(".task(id: exerciseNames.joined(separator: \"|\")) { await loadExerciseDetails() }"))
        let loadStart = try #require(preview.range(of: "private func loadExerciseDetails() async"))
        let loadEnd = try #require(preview.range(of: "private var plannedMuscles",
                                                 range: loadStart.upperBound..<preview.endIndex))
        let loadBody = String(preview[loadStart.lowerBound..<loadEnd.lowerBound])
        #expect(loadBody.contains("Task.detached"))
        #expect(loadBody.contains("ModelContext(container)"))
        #expect(!loadBody.contains("context.fetch"))

        let components = try watch("WatchV4Components.swift")
        #expect(components.contains("private final class WatchCachedThumbnail"))
        #expect(components.contains("NSCache<NSString, WatchCachedThumbnail>"))
        #expect(components.contains("static func thumbnail(named"))
        #expect(components.contains("CGImageSourceCreateThumbnailAtIndex"))
        let thumbnailStart = try #require(components.range(of: "struct WatchExerciseThumbnail"))
        let thumbnailBody = String(components[thumbnailStart.lowerBound...])
        #expect(thumbnailBody.contains(".task(id:"))
        #expect(thumbnailBody.contains("WatchExerciseImageLoader.thumbnail("))
        #expect(!thumbnailBody.contains("WatchExerciseImageLoader.image("))
    }
}
