import Foundation
import Testing
@testable import CadenceWorkoutFeatures

/// Fourth field test of 2026-12-24: Watch strength, yoga and taps; phone Today
/// and intervals.
struct FieldTest20261224NightTests {
    private let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    private func watch(_ name: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent("Cadence/Cadence Watch App Watch App/\(name)"), encoding: .utf8)
    }

    private func phone(_ path: String) throws -> String {
        try String(contentsOf: root.appendingPathComponent("Cadence/Cadence/\(path)"), encoding: .utf8)
    }

    private func order(_ text: String, _ parts: [String]) throws {
        var from = text.startIndex
        for part in parts {
            let found = try #require(text.range(of: part, range: from..<text.endIndex), "\(part)")
            from = found.upperBound
        }
    }

    // MARK: One tap is enough

    @Test func aFirstTapNeverWaitsAndAQuickSecondOneIsRecognized() {
        var taps = WatchDoubleTapDetector()
        let start = Date(timeIntervalSince1970: 1_000)
        // Mutating calls cannot sit inside #expect.
        var results: [Bool] = []
        for offset in [0, 0.3, 0.5, 5] {
            results.append(taps.isSecondTap(at: start.addingTimeInterval(offset)))
        }
        #expect(results == [false, true, false, false], "a third tap starts over")
    }

    @Test func everyWatchButtonTakesTheWholeTapAndNothingCompetesForIt() throws {
        let folder = root.appendingPathComponent("Cadence/Cadence Watch App Watch App")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        #expect(files.count > 100)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains(".buttonStyle(.plain)"), "\(file.lastPathComponent)")
            #expect(!text.contains("TapGesture(count: 2)"), "\(file.lastPathComponent)")
        }
        for name in ["WatchSetKeypadView.swift", "WatchCardioView.swift"] {
            try order(try watch(name), [".background {", "Color.clear", ".focusable()", ".digitalCrownRotation("])
        }
        #expect(try watch("WatchPageChrome.swift").contains(".allowsHitTesting(false)\n            }"))
        try order(try watch("WatchStrengthPages.swift"),
                  ["TimelineView(.periodic", "pausedTimes", "}", "Button(\"Resume\")"])
    }

    // MARK: Watch titles

    @Test func titlesReachTheClockLineFromAboveAndBelow() {
        #expect(WatchTickerPresentation.titleDrop(pageTop: 0) == 0)
        #expect(WatchTickerPresentation.titleDrop(pageTop: 74) == 74)
        #expect(WatchTickerPresentation.titleDrop(pageTop: -37) == -37)
        #expect(WatchTickerPresentation.titleDrop(pageTop: 500) == 120)
    }

    @Test func screensHaveTheRequestedTitles() throws {
        #expect(try watch("WatchStrengthPages.swift").contains("\"Paused\" : \"Controls\""))
        #expect(try watch("WatchStrengthSummaryView.swift").contains(".watchScreenTitle(\"Summary\", showsBack: false)"))
        #expect(try watch("WatchYogaPauseSummaryView.swift").contains(".watchScreenTitle(\"Controls\", showsBack: false)"))
        #expect(try watch("WatchYogaPoseListView.swift").contains(".watchScreenTitle(\"Poses\", showsBack: false)"))
        #expect(try watch("WatchYogaSummaryView.swift").contains(".watchScreenTitle(\"Summary\", showsBack: false)"))
    }

    // MARK: Watch strength

    @Test func readyMadeRoutinesCannotBeClearedOrAddedTo() throws {
        let preview = try watch("WatchStrengthPreview.swift")
        try order(preview, ["if isBuildingOwnRoutine {", "WatchPreviewAddExerciseView(", "Button(\"Clear\")"])
        #expect(preview.contains("var isBuildingOwnRoutine: Bool { launch.exerciseNames.isEmpty }"))
        #expect(!(try watch("WatchRoutineOverviewView.swift")).contains("WatchPrimaryStartButton"))
    }

    @Test func setEntryShowsNameThenSetThenPartnerRow() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        try order(keypad, ["private func bodyContent", "header(card)", "fields(card)",
                           "lifterRow(lifter)", "WatchSetEffortModeRow(", "watchSet.details"])
        #expect(keypad.contains("WatchMenuCardButtonStyle("))
    }

    @Test func loggingASetGoesStraightToRest() throws {
        let view = try watch("WatchStrengthView.swift")
        #expect(!view.contains("MomentOverlay"))
        #expect(!view.contains("showMoment"))
        #expect((try? watch("WatchStrengthSavedMomentView.swift")) == nil)
        #expect(try watch("WatchRestView.swift").contains("Text(\"New record\")"))
    }

    @Test func exerciseRowsSaySetsBelowTheNameAndEndWithAChevron() throws {
        let home = try watch("WatchStrengthHomeView.swift")
        try order(home, ["private func row(", "\"Set \\(presentation.completedSetCount)/\\(presentation.plannedSetCount)\"",
                         "Text(exercise.name.localizedExerciseName)", "Text(muscle)", "Text(progressText)", "chevron.right"])
    }

    @Test func strengthSummaryHasNoRetryButton() throws {
        let summary = try watch("WatchStrengthSummaryView.swift")
        #expect(!summary.contains("Retry"))
        #expect(summary.contains("strengthCompletionOutbox.flush()"))
    }

    // MARK: Watch yoga

    @Test func posePhotosShareOneHeight() {
        func width(_ w: Double, _ h: Double) -> Double {
            WatchYogaPoseImageLayout.width(imageWidth: w, imageHeight: h, available: 180)
        }
        #expect(width(100, 100) == WatchYogaPoseImageLayout.height)
        #expect(width(300, 200) == WatchYogaPoseImageLayout.height * 1.5)
        #expect(width(100, 200) == WatchYogaPoseImageLayout.height / 2)
        #expect(width(1_000, 100) == 180, "trimmed at the sides, never shorter")
        #expect(width(0, 0) > 0)
    }

    @Test func activePoseStartsWithProgressThenPhotoThenTimeThenNext() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        try order(player, ["private var activePosePage", "WatchLinearProgressBar(", "ScrollView {",
                           "WatchYogaPoseImage(", "WatchMetricText(", "statusLine(step)"])
        let concept = try watch("WatchConceptComponents.swift")
        try order(concept, ["struct WatchConceptNextPoseView", "\"Next: \\(name)\"", "alwaysScroll: true"])
    }

    @Test func theOpenPoseListIsNotRedrawnEverySecond() throws {
        func applies(_ open: Bool, _ elapsed: Int) -> Bool {
            WatchYogaPoseListClock.appliesTime(listIsOpen: open, elapsed: elapsed, remainingInPose: 20)
        }
        #expect(applies(false, 1))
        #expect(!applies(true, 19))
        #expect(applies(true, 20), "the marked pose still moves on")
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(player.contains("if !isOpen { reconcile(force: true) }"))
        try order(try watch("WatchYogaPoseListView.swift"),
                  ["LazyVStack", "Text(verbatim: routineName)", "ForEach(rows)"])
    }

    // MARK: Phone

    @Test func theCurrentIntervalIsTintedWithoutChangingTheLayout() throws {
        let picker = try phone("Features/Cardio/IntervalChangeView.swift")
        #expect(picker.contains(".background(option.id == selectedID ? CadenceTheme.accent.opacity(0.18) : Color.clear)"))
        #expect(picker.contains(".accessibilityAddTraits(option.id == selectedID ? .isSelected : [])"))
        let row = try phone("Features/Cardio/CardioModeSelectionView.swift")
        try order(row, ["showingPicker = true", "Text(interval.subtitle)", "chevron.right", "cardio.interval.change"])
    }

    @Test func intervalWorkoutsHaveNoBandAcrossTheMiddle() throws {
        let view = try phone("Features/Intervals/IntervalView.swift")
        #expect(!view.contains("IntervalPhaseBackground"))
        #expect(view.contains("CadenceTheme.background.ignoresSafeArea()"))
        let leaves = try phone("Features/Intervals/IntervalLiveLeaves.swift")
        #expect(leaves.contains("case .warning: return CadenceTheme.warning"))
    }
}
