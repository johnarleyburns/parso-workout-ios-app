import Foundation
import Testing

/// Structural guards for the 2026-12-21 Watch redesign: no top toolbar
/// buttons (including back chevrons), large bottom actions, vertically
/// scrollable faces, floating warm-up/cool-down toolbars, the fixed active
/// strength pager order, and Coach's Pick's title/routine name.
struct WatchRedesign20261221GuardTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CadenceFeaturesTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // CadenceCore
            .deletingLastPathComponent() // repo root
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    @Test func topToolbarButtonsBecomeBottomActionsAndEveryFaceScrolls() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains(".safeAreaInset(edge: .bottom, spacing: 0)"))
        #expect(chrome.contains("watch.bottomActions"))
        #expect(chrome.contains("WatchStatusRowHeader(title: title, leading: leading, trailing: trailing)"))
        // The shared status-row header renders only its title; the action
        // closures are attached to the bottom safe-area footer instead.
        let headerStart = try #require(chrome.range(of: "struct WatchStatusRowHeader"))
        let headerEnd = try #require(chrome.range(of: "/// Draws a screen's leading title",
                                                 range: headerStart.upperBound..<chrome.endIndex))
        let header = String(chrome[headerStart.lowerBound..<headerEnd.lowerBound])
        #expect(header.contains("titleView"))
        let bodyStart = try #require(header.range(of: "var body: some View"))
        let headerBody = String(header[bodyStart.lowerBound...])
        #expect(!headerBody.contains("            leading\n"))
        #expect(!headerBody.contains("            trailing\n"))

        let components = try watch("WatchKitComponents.swift")
        let backStart = try #require(components.range(of: "struct WatchBackButton"))
        let backTail = String(components[backStart.lowerBound...])
        #expect(backTail.contains("Label(\"Dismiss\""))
        #expect(backTail.contains("WatchPillStyle(kind: .secondary)"))
        #expect(!backTail.contains("chevron.left"))

        let scrollRequired = [
            "WatchPhaseTimerView.swift",
            "WatchCardioControlsView.swift",
            "WatchCardioStartingView.swift",
            "WatchCardioView.swift",
            "WatchCardioSetupView.swift",
            "WatchIntervalPhaseViews.swift",
            "WatchRestView.swift",
            "WatchSetKeypadView.swift",
            "WatchSetDirectEntryViews.swift",
            "WatchSetFailureViews.swift",
            "WatchStrengthPages.swift",
        ]
        for name in scrollRequired {
            let text = try watch(name)
            #expect(text.contains("ScrollView"), "\(name) must be vertically scrollable")
        }

        // Every Watch face with a screen title ships inside a scrollable
        // container (List or ScrollView); only the shared chrome/title files
        // and screenshot-only wrappers are exempt.
        let watchRoot = root().appendingPathComponent("Cadence/Cadence Watch App Watch App")
        let files = try FileManager.default.contentsOfDirectory(at: watchRoot, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "swift" {
            let name = file.lastPathComponent
            if name == "WatchPageChrome.swift" || name == "WatchTickerTitle.swift"
                || name.hasPrefix("WatchScreenshot") { continue }
            let text = try String(contentsOf: file, encoding: .utf8)
            guard text.contains(".watchScreenTitle") else { continue }
            let scrolls = text.contains("ScrollView")
                || text.contains("List {")
                || text.contains("List(")
                || text.contains("WatchSummaryScrollView")
            #expect(scrolls, "\(name) has a Watch face title outside a vertical scroll container")
        }

        let addPreview = try watch("WatchAddExerciseSubviews.swift")
        #expect(!addPreview.contains("chevron.left"))
        #expect(addPreview.contains("WatchBackButton(action: onBack)"))
        let suggested = try watch("WatchSuggestedExerciseView.swift")
        #expect(!suggested.contains("chevron.left"))
        #expect(suggested.contains("WatchBackButton {"))
    }

    @Test func warmUpAndCoolDownToolbarsFloatAboveTheirScrollContent() throws {
        let warmUp = try watch("WatchWarmUpView.swift")
        let coolDown = try watch("WatchCoolDownView.swift")
        #expect(warmUp.contains("WatchPhaseTimerView("))
        #expect(coolDown.contains("WatchPhaseTimerView("))

        let phase = try watch("WatchPhaseTimerView.swift")
        #expect(phase.contains("ScrollView"))
        #expect(phase.contains("floatingToolbar"))
        #expect(phase.contains(".safeAreaInset(edge: .bottom, spacing: 0)"))
        #expect(phase.contains("WatchSetActionButtonStyle"))
        #expect(phase.contains("floatingToolbar\""))
        #expect(!phase.contains("pause"))
        #expect(!phase.contains("addOneMinute"))

        let interval = try watch("WatchIntervalPhaseViews.swift")
        #expect(interval.contains("watchInterval.phaseFloatingToolbar"))
        #expect(interval.contains(".regularMaterial"))
        #expect(interval.contains(".safeAreaInset(edge: .bottom, spacing: 0)"))
    }

    @Test func activeStrengthPagerKeepsFindExerciseAtAFixedPage() throws {
        let strength = try watch("WatchStrengthView.swift")
        #expect(strength.contains("enum Page: Hashable { case summary, exercises, setEntry, findExercise, heart }"))
        let tags = [".tag(Page.summary)", ".tag(Page.exercises)", ".tag(Page.setEntry)",
                    ".tag(Page.findExercise)", ".tag(Page.heart)"]
        let positions = try tags.map { tag -> Int in
            let range = try #require(strength.range(of: tag))
            return strength.distance(from: strength.startIndex, to: range.lowerBound)
        }
        #expect(positions == positions.sorted())
        #expect(strength.contains(".watchPageIndex(current: pageIndex, count: 5)"))
        #expect(strength.contains("WatchPagePosition(current: pageIndex, count: 5)"))
        #expect(strength.contains("case .addExercise:\n                page = .findExercise"))
        #expect(strength.contains("if page == .findExercise {"))

        let pages = try watch("WatchStrengthPages.swift")
        #expect(pages.contains("watchManager.isPaused ? \"Paused\" : \"Summary\""))
        let home = try watch("WatchStrengthHomeView.swift")
        #expect(home.contains(".watchScreenTitle(\"Exercises\", showsBack: false)"))
        #expect(home.components(separatedBy: "onSelect()").count - 1 == 1)
    }

    @Test func coachsPickShowsItsOwnTitleAndCustomRoutineName() throws {
        let suggested = try watch("WatchHomeSuggestedStrengthView.swift")
        #expect(suggested.contains(".watchScreenTitle(\"Coach's Pick\")"))
        #expect(!suggested.contains(".watchScreenTitle(\"Strength\")"))
        #expect(!suggested.contains(".watchScreenTitle(\"Suggested\")"))
        #expect(suggested.contains("filled.title = String(localized: \"Custom Routine\")"))
        #expect(!suggested.contains("launch.title = \"Lift\""))

        let builder = try source("CadenceCore/Sources/CadenceWorkoutFeatures/WatchMesocycleInputBuilder.swift")
        #expect(builder.contains("launch.title = String(localized: \"Custom Routine\""))
        #expect(builder.contains("var launch = CoachSuggestionWatchBridge.launch"))

        let screenshotData = try watch("WatchScreenshotData.swift")
        #expect(screenshotData.contains("WatchLiftLaunch(title: \"Custom Routine\""))

        let watchCatalog = try watch("Localizable.xcstrings")
        #expect(watchCatalog.contains("\"Custom Routine\""))
        let featureCatalog = try source("CadenceCore/Sources/CadenceFeatures/Resources/Localizable.xcstrings")
        #expect(featureCatalog.contains("\"Custom Routine\""))
    }
}
