import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Guards for the 2026-12-18 Cardio field-test requirements (C1–C5).
struct WatchCardioFieldTest20261218Tests {
    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    private func slice(_ text: String, from: String, to: String) throws -> String {
        let start = try #require(text.range(of: from))
        let end = try #require(text.range(of: to, range: start.upperBound..<text.endIndex))
        return String(text[start.lowerBound..<end.lowerBound])
    }

    @Test func runSteadyStateAndIntervalsSetupAreVerticallyScrollable() throws {
        let setup = try watch("WatchCardioSetupView.swift")
        let chooser = try slice(setup, from: "private var chooserContent", to: "// MARK: Steady setup")
        #expect(chooser.contains("ScrollView"))
        #expect(chooser.contains("WatchCardioModeChooser("))

        let steady = try slice(setup, from: "private var steadySetupContent", to: "private var optionsSheet")
        #expect(steady.contains("ScrollView"))
        #expect(steady.contains("WatchTitleSubtitleCard(title: modeTitle(mode)"))
        #expect(steady.contains("watch.cardio.gps"))
        #expect(steady.contains("startButton(title: buttonTitle)"))
        #expect(!steady.contains("WatchCardioGoalOptions("))
        #expect(!steady.contains("WatchWorkoutViewsView("))

        let review = try slice(setup, from: "private var intervalReviewContent", to: "private func startButton")
        #expect(review.contains("ScrollView"))
        #expect(review.contains("watch.cardio.interval.change"))
        #expect(!review.contains("watch.cardio.interval.warmup"))
        #expect(startButtonRowIsBeforeIntervalReviewStart(review))
        #expect(review.contains("startButton(title: \"Start\")"))
        #expect(review.contains(".frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)"))

        #expect(setup.contains(".watchScreenTitle(ticker: displayName, showsBack: false)"))
        #expect(setup.contains("watch.cardio.setup.options"))
        #expect(setup.contains("WatchCardioGoalOptions("))
        #expect(setup.contains("WatchBackButton { dismiss() }"))
    }

    @Test func boxingWorkLabelAndButtonsUseTighterMargins() throws {
        let modes = try watch("WatchCardioModeViews.swift")
        let row = try slice(modes, from: "private func boxingChoiceRow", to: "        .frame(maxWidth: .infinity, minHeight: 48)")
        #expect(row.contains("HStack(spacing: 4)"))
        #expect(row.contains(".fixedSize(horizontal: true, vertical: false)"))
        #expect(row.contains(".frame(width: 46, height: 46)"))
        let boxing = try watch("WatchCardioModeViews.swift")
        #expect(boxing.contains(".padding(.horizontal, 2)"))

        let setup = try watch("WatchIntervalSetupView.swift")
        #expect(setup.contains(".padding(.horizontal, 4)"))
        #expect(setup.contains("HStack(spacing: 4)"))
        #expect(setup.contains(".fixedSize(horizontal: true, vertical: false)"))
        #expect(setup.contains(".frame(width: 46, height: 46)"))
    }

    @Test func longCardioTitlesUseTheClippedTickerTitle() throws {
        #expect(!WatchTickerPresentation.needsScroll(textWidth: 80, available: 104))
        #expect(WatchTickerPresentation.needsScroll(textWidth: 160, available: 104))
        #expect(WatchTickerPresentation.offset(elapsed: 0, textWidth: 160, available: 104) == 0)
        #expect(WatchTickerPresentation.offset(elapsed: 1, textWidth: 160, available: 104) == -28)
        let looped = WatchTickerPresentation.offset(elapsed: 100, textWidth: 160, available: 104)
        #expect(looped <= 0)
        #expect(looped >= -(160 + WatchTickerPresentation.gap))

        let ticker = try watch("WatchTickerTitle.swift")
        #expect(ticker.contains("TimelineView(.animation"))
        #expect(ticker.contains("WatchTickerPresentation.offset"))
        #expect(ticker.contains(".clipped()"))
        #expect(ticker.contains("func watchScreenTitle(ticker title: String, showsBack: Bool = true)"))
        #expect(ticker.contains("WatchTickerPresentation.toolbarBackWidth"))
        #expect(ticker.contains("WatchTickerPresentation.toolbarWidth"))

        let cardio = try watch("WatchCardioView.swift")
            + (try watch("WatchIntervalPhaseViews.swift"))
            + (try watch("WatchCardioStartingView.swift"))
            + (try watch("WatchCardioSetupView.swift"))
        #expect(cardio.contains(".watchScreenTitle(ticker: faceTitle, showsBack: false)"))
        #expect(cardio.contains(".watchScreenTitle(ticker: titleLine, showsBack: false)"))
        #expect(cardio.contains(".watchScreenTitle(ticker: pageTitle, showsBack: false)"))
        #expect(cardio.contains(".watchScreenTitle(ticker: sport, showsBack: false)"))
        #expect(cardio.contains(".watchScreenTitle(ticker: displayName, showsBack: false)"))
    }

    private func startButtonRowIsBeforeIntervalReviewStart(_ review: String) -> Bool {
        guard let change = review.range(of: "watch.cardio.interval.change"),
              let start = review.range(of: "startButton(title: \"Start\")") else { return false }
        return change.lowerBound < start.lowerBound
    }

    @Test func intervalsHaveNoFloatingSkipButton() throws {
        let interval = try watch("WatchIntervalView.swift")
        #expect(!interval.contains(".overlay(alignment: .topTrailing)"))
        #expect(!interval.contains(".overlay(alignment: .bottomTrailing)"))
        #expect(!interval.contains("private var showsFloatingSkip: Bool"))
        #expect(!interval.contains("watchInterval.skip.floating"))
        #expect(!interval.contains("Image(systemName: \"chevron.forward.2\")"))
        #expect(interval.contains("skipPhase()"))
        let phases = try watch("WatchIntervalPhaseViews.swift")
        #expect(!phases.contains("watchInterval.phaseSkip"))
        #expect(!phases.contains("watchInterval.phasePause"))
        #expect(!phases.contains("watchInterval.phaseAdd"))
        #expect(!phases.contains("phaseFloatingToolbar"))
    }

    @Test func activeCardioTimingRowShowsElapsedLeftAndRemainingRight() throws {
        #expect(WatchCardioPlanTarget.remaining(elapsed: 75, durationSeconds: 120) == 45)
        #expect(WatchCardioPlanTarget.remaining(elapsed: 200, durationSeconds: 120) == 0)
        #expect(WatchCardioPlanTarget.remaining(elapsed: 75, durationSeconds: nil) == nil)
        #expect(WatchCardioPlanTarget.remaining(elapsed: 75, durationSeconds: 0) == nil)

        let row = try watch("WatchCardioTimingRow.swift")
        let elapsed = try #require(row.range(of: "Text(verbatim: elapsedText)"))
        let spacer = try #require(row.range(of: "Spacer(minLength: 4)"))
        let remaining = try #require(row.range(of: "Text(verbatim: remainingText)"))
        #expect(elapsed.lowerBound < spacer.lowerBound)
        #expect(spacer.lowerBound < remaining.lowerBound)
        #expect(row.contains("watch.cardio.elapsed"))
        #expect(row.contains("watch.cardio.remaining"))

        let overview = try watch("WatchCardioMetricFaces.swift")
        #expect(overview.contains("WatchCardioPlanTarget.remaining("))
        #expect(overview.contains("WatchCardioTimingRow("))
        let detail = try watch("WatchCardioDetailFaces.swift")
        #expect(detail.contains("WatchCardioTimingRow("))
        let interval = try watch("WatchIntervalPhaseViews.swift")
        #expect(interval.contains("WatchCardioTimingRow("))
        #expect(interval.contains("remainingText: WatchIntervalTint.formatTime(runner.overallRemaining)"))
        #expect(interval.contains("elapsedText: WatchIntervalTint.formatTime(runner.elapsed)"))
    }
}
