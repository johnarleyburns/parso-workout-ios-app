import Foundation
import Testing
import CadenceWorkoutFeatures

/// Structural and pure-value guards for the 2026-12-18 Watch follow-up
/// requirements: status-row titles/clock alignment, yoga preview/active fixes,
/// Boxing setup/active controls, general ticker/set-entry polish, warm-up skip,
/// and interval work/rest naming/layout.
struct WatchFollowUpFieldTest20261218Tests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    // MARK: - WT1–WT4: titles, clock alignment, ticker, chevrons, set entry

    @Test func watchTitlesShareTheClockRowAndReserveTheUpperRightClock() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains("enum WatchTopRowLayout"))
        #expect(chrome.contains("static let clockReserve: CGFloat = 54"))
        #expect(chrome.contains("proxy.safeAreaInsets.top"))
        #expect(chrome.contains(".ignoresSafeArea(edges: .top)"))
        #expect(chrome.contains(".toolbar(.hidden, for: .navigationBar)"))
        #expect(chrome.contains("padding(.trailing, WatchTopRowLayout.clockReserve)"))
        #expect(chrome.contains("WatchStatusRowHeader(title: title, leading: leading, trailing: trailing)"))
        #expect(chrome.contains("WatchBackButton(action: action)"))

        let ticker = try watch("WatchTickerTitle.swift")
        #expect(ticker.contains("WatchStatusRowScreen("))
        #expect(ticker.contains("WatchTickerPresentation.toolbarBackWidth"))
        #expect(ticker.contains("WatchTickerPresentation.toolbarWidth"))
        #expect(ticker.contains("WatchTickerPresentation.toolbarBackTrailingWidth"))
        #expect(WatchTickerPresentation.toolbarBackWidth >= 64)
        #expect(WatchTickerPresentation.toolbarBackTrailingWidth > 0)
        // 41 mm width is 176 pt; every title/control combination stays left of
        // the system clock reserve.
        #expect(8 + 24 + 4 + WatchTickerPresentation.toolbarBackTrailingWidth + 4 + 32 + 54 <= 176)
        #expect(8 + 24 + 4 + WatchTickerPresentation.toolbarBackWidth + 54 <= 176)
        #expect(8 + WatchTickerPresentation.toolbarWidth + 54 <= 176)
        #expect(8 + 4 + WatchTickerPresentation.toolbarTrailingWidth + 4 + 32 + 54 <= 176)
    }

    @Test func exerciseDetailTickerPreviewChevronAndSetEntryNameSpace() throws {
        let info = try watch("WatchSuggestedExerciseInfoView.swift")
        #expect(info.contains(".watchScreenTitle(ticker: exercise?.name.localizedExerciseName ?? name)"))
        let keypadInfo = try watch("WatchSetKeypadView+Info.swift")
        #expect(keypadInfo.contains(".watchScreenTitle(ticker: card.exerciseName.localizedExerciseName, showsBack: false)"))

        let preview = try watch("WatchStrengthPreview.swift")
        let rowStart = try #require(preview.range(of: "private func exerciseRow("))
        let rowEnd = try #require(preview.range(of: "private func setCount(",
                                                 range: rowStart.upperBound..<preview.endIndex))
        let row = String(preview[rowStart.lowerBound..<rowEnd.lowerBound])
        #expect(row.contains("chevron.right"))
        #expect(row.contains("infoExercise = name"))

        let keypad = try watch("WatchSetKeypadView.swift")
        let titleStart = try #require(keypad.range(of: "private func titleRow"))
        let titleEnd = try #require(keypad.range(of: "private var currentSetType",
                                                  range: titleStart.upperBound..<keypad.endIndex))
        let titleRow = String(keypad[titleStart.lowerBound..<titleEnd.lowerBound])
        // The name moved to the ticker title; this row says which set it is.
        #expect(keypad.contains(".watchScreenTitle(verbatim: card.exerciseName.localizedExerciseName, showsBack: false)"))
        #expect(titleRow.contains("WatchSetHeaderFormat.progressText(card)"))
        #expect(titleRow.contains(".fixedSize(horizontal: false, vertical: true)"))
    }

    // MARK: - YG1–YG5: Yoga preview, active, info, complete, exit

    @Test func yogaPreviewAllowsTwoLinesForEnglishAndSanskrit() throws {
        let detail = try watch("WatchYogaRoutineDetailView.swift")
        let start = try #require(detail.range(of: "private func poseRow("))
        let row = String(detail[start.lowerBound...])
        #expect(row.components(separatedBy: ".lineLimit(2)").count - 1 >= 2)
        #expect(row.components(separatedBy: ".fixedSize(horizontal: false, vertical: true)").count - 1 >= 2)
        #expect(row.contains("Text(step.pose.text(for: locale.identifier).name)"))
        #expect(row.contains("Text(step.pose.sanskritName)"))
    }

    @Test func activeYogaHidesDuplicateNamesAndShowsInlineDetails() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(!player.contains("poseNames"))
        #expect(!player.contains("Text(step.pose.sanskritName)"))
        let active = try #require(player.range(of: "private var activePosePage"))
        let activeEnd = try #require(player.range(of: "private func statusLine", range: active.upperBound..<player.endIndex))
        #expect(!String(player[active.lowerBound..<activeEnd.lowerBound]).contains("Text(step.pose.text(for: locale.identifier).name)"))
        #expect(!player.contains(".sheet(item: $infoPose)"))
        #expect(!player.contains("infoPose"))
        #expect(!player.contains("WatchYogaFloatingButton("))
        #expect(!player.contains("identifier: \"watchYoga.next\""))
        #expect(player.contains("WatchYogaPoseTextSections(pose: step.pose)"))
        #expect(!player.contains(".transition(.identity)"))

        let guide = try watch("WatchYogaPoseGuideView.swift")
        #expect(guide.contains("var onBack: (() -> Void)? = nil"))
        #expect(guide.contains("if let onBack"))
        #expect(guide.contains("WatchBackButton"))
        #expect(guide.contains("WatchYogaPoseTextSections(pose: pose"))
    }

    @Test func yogaCompleteStopsClockAndPosesAndReturnsHome() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(player.contains(".task(id: showingSummary)"))
        #expect(player.contains("while !Task.isCancelled && !showingSummary && !didSave"))
        #expect(player.contains("guard !showingSummary, !didSave, !runner.isPaused, !runner.isFinished"))
        #expect(player.contains("if !runner.isFinished { runner.pause() }"))
        #expect(player.contains(".watchScreenTitle(alwaysTicker: navigationTitleText)"))
        #expect(player.contains(".watchScreenTitle(\"Summary\", showsBack: false)"))

        let detail = try watch("WatchYogaRoutineDetailView.swift")
        #expect(detail.contains("WatchYogaRoutinePlayerView(plan: plan)"))
        #expect(!detail.contains("onDone: {"))
        #expect(detail.contains("WatchBackButton { dismiss() }"))
    }

    // MARK: - BX1–BX3, CW1, C6: Boxing and interval/cardio controls

    @Test func boxingRoundsRowDefaultsToEightAndSetOpensPicker() throws {
        let modes = try watch("WatchCardioModeViews.swift")
        #expect(modes.contains("@State private var rounds = 8"))
        let start = try #require(modes.range(of: "HStack(spacing: 4) {\n                    Text(\"Rounds\")"))
        let end = try #require(modes.range(of: ".frame(maxWidth: .infinity, minHeight: 48)",
                                            range: start.upperBound..<modes.endIndex))
        let row = String(modes[start.lowerBound..<end.lowerBound])
        #expect(row.contains("Text(\"Set\")"))
        #expect(row.contains("Circle().fill(WatchTone.primary)"))
        #expect(row.contains("Text(verbatim: \"\\(rounds)\")"))
        #expect(row.contains("Circle().fill(WatchTone.accent)"))
        #expect(row.contains(".accessibilityIdentifier(\"boxing.rounds.set\")"))
        #expect(row.contains(".accessibilityIdentifier(\"boxing.rounds\")"))
        #expect(row.components(separatedBy: "Button {").count - 1 == 1)
        #expect(modes.contains(".watchScreenTitle(\"Rounds\", showsBack: false)"))
        #expect(modes.contains("WatchBackButton { showingRounds = false }"))
    }

    @Test func intervalsHideFloatingSkipAndKeepSystemClockVisible() throws {
        let interval = try watch("WatchIntervalView.swift")
        let phases = try watch("WatchIntervalPhaseViews.swift")
        #expect(!interval.contains("showsFloatingSkip"))
        #expect(!interval.contains("watchInterval.skip.floating"))
        #expect(!interval.contains("statusBarHidden"))
        #expect(!phases.contains("statusBarHidden"))
        #expect(!phases.contains("WatchToolbarClock"))
    }

    @Test func intervalWorkRestUsesCombinedNameSmallerTimerAndTopLayout() throws {
        #expect(WatchIntervalTitlePresentation.title(cardioType: "Cycle", intervalName: "Tabata")
            == "Cycle: Tabata")
        #expect(WatchIntervalTitlePresentation.title(cardioType: "Boxing", intervalName: "Boxing")
            == "Boxing")
        #expect(WatchIntervalTitlePresentation.title(cardioType: "Cycle", intervalName: "Cycle: Tabata")
            == "Cycle: Tabata")
        #expect(WatchIntervalTitlePresentation.title(cardioType: "Cycle", intervalName: "")
            == "Cycle")
        #expect(WatchIntervalTitlePresentation.title(cardioType: "", intervalName: "Tabata")
            == "Tabata")

        let phases = try watch("WatchIntervalPhaseViews.swift")
        #expect(phases.contains("WatchIntervalTitlePresentation.title(cardioType: kind, intervalName: plan.name)"))
        #expect(phases.contains(".watchScreenTitle(ticker: titleLine, showsBack: false)"))
        #expect(phases.contains("baseSize: 32"))
        let round = try #require(phases.range(of: "Text(phaseHeadline)"))
        let timer = try #require(phases.range(of: "WatchMetricText(text: WatchIntervalTint.formatTime(runner.phaseRemaining),",
                                               range: round.lowerBound..<phases.endIndex))
        #expect(round.lowerBound < timer.lowerBound)
        #expect(!phases.contains("Color.clear"))

        let interval = try watch("WatchIntervalView.swift")
        #expect(!interval.contains(".overlay(alignment: .topTrailing)"))
        #expect(!interval.contains(".overlay(alignment: .bottomTrailing)"))
        #expect(!interval.contains("watchInterval.skip.floating"))
    }
}
