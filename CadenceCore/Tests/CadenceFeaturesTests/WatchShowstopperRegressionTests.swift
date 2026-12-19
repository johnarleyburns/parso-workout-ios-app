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

    /// Every Watch screen title must supply a back/dismiss control. The default
    /// Watch title modifier now includes one; only the listed root, swipe-page,
    /// and in-session work surfaces may opt out, and custom leading closures
    /// must include WatchBackButton.
    @Test func everyWatchScreenHasAnEscape() throws {
        let allowedNoBack: Set<String> = [
            ".watchScreenTitle(\"Today\", showsBack: false)",
            ".watchScreenTitle(\"This Week\", showsBack: false)",
            ".watchScreenTitle(\"Muscles\", showsBack: false)",
            ".watchScreenTitle(\"Routines\", showsBack: false)",
            ".watchScreenTitle(\"Workouts\", showsBack: false)",
            ".watchScreenTitle(\"Review\", showsBack: false)",
            ".watchScreenTitle(navigationTitleText, showsBack: showingSummary)",
            ".watchScreenTitle(\"Complete\", showsBack: false)",
            ".watchScreenTitle(title, showsBack: false)",
            ".watchScreenTitle(\"On iPhone\", showsBack: false)",
            ".watchScreenTitle(\"Storage\", showsBack: false)",
            ".watchScreenTitle(nextExerciseTitle, showsBack: false)",
            ".watchScreenTitle(pageTitle, showsBack: false)",
            ".watchScreenTitle(\"Heart rate\", showsBack: false)",
            ".watchScreenTitle(\"Exercises\", showsBack: false)",
            ".watchScreenTitle(target.title, showsBack: false, trailing: {",
            ".watchScreenTitle(sport, showsBack: false)",
            ".watchScreenTitle(\"Controls\", showsBack: false)",
            ".watchScreenTitle(\"Not saved\", showsBack: false)",
            ".watchScreenTitle(WatchSetHeaderFormat.progressTitle(card), showsBack: false)",
            ".watchScreenTitle(faceTitle, showsBack: false)",
            ".watchScreenTitle(titleLine, showsBack: false)",
            ".watchScreenTitle(ticker: faceTitle, showsBack: false)",
            ".watchScreenTitle(ticker: titleLine, showsBack: false)",
            ".watchScreenTitle(ticker: pageTitle, showsBack: false)",
            ".watchScreenTitle(ticker: sport, showsBack: false)",
            ".watchScreenTitle(ticker: savedTitle, showsBack: false)",
        ]
        let customLeadingAllowed: Set<String> = [
            "Today's sets", "Intervals", "Equipment", "Rep Scheme", "Planned",
            "Undo log", "Rounds", "All Cardio",
        ]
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
            let lines = text.components(separatedBy: "\n")
            for (index, line) in lines.enumerated() where line.contains(".watchScreenTitle(") {
                titleCalls += 1
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if line.contains("showsBack: false") {
                    #expect(allowedNoBack.contains(trimmed),
                            "\(name):\(index + 1) opted out of back without a guard allowance: \(trimmed)")
                } else if line.contains("showsBack: showingSummary") {
                    #expect(trimmed.contains("showsBack: showingSummary"),
                            "\(name):\(index + 1) unexpected conditional back opt-out")
                } else if line.contains("trailing:") {
                    continue
                } else if line.hasSuffix("{") {
                    let tail = lines[index..<min(lines.count, index + 4)].joined(separator: "\n")
                    let isKnownCustom = customLeadingAllowed.contains { token in
                        line.contains("\"\(token)\"") || line.contains("Edit set")
                    }
                    #expect(isKnownCustom || !tail.contains("WatchHeaderButton"),
                            "\(name):\(index + 1) custom leading title needs an explicit back button")
                    #expect(tail.contains("WatchBackButton") || tail.contains("WatchHeaderButton"),
                            "\(name):\(index + 1) custom leading title has no back button: \(tail)")
                }
            }
        }
        #expect(titleCalls > 50)

        let about = try watch("WatchAboutView.swift")
        #expect(about.contains(".watchScreenTitle(\"About\")"))
        #expect(!about.contains("showsBack: false"))
        let settings = try watch("WatchSettingsView.swift")
        #expect(settings.contains(".watchScreenTitle(\"Settings\")"))
        #expect(!settings.contains("showsBack: false"))
        let extras = try watch("WatchExerciseExtrasViews.swift")
        #expect(extras.contains(".watchScreenTitle(\"Pinned note\")"))
        #expect(!extras.contains("showsBack: false"))
        let info = try watch("WatchSuggestedExerciseInfoView.swift")
        #expect(info.contains(".watchScreenTitle("))
        #expect(!info.contains("showsBack: false"))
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
