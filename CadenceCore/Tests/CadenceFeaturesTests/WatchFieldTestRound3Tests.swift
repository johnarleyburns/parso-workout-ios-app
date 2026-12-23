import Foundation
import Testing
import CadenceCore
import CadenceWorkoutFeatures

/// Guards for the 2026-12-18 Watch field-test round-3 follow-up: interval
/// warm-up removal, warm-up/interval top spacing, floating skip removal,
/// cardio saved titles in the toolbar, distinct Hot 26 photos, active yoga
/// layout/details, and automatic toolbar-title tickers everywhere.
struct WatchFieldTestRound3Tests {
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

    private func slice(_ text: String, from: String, to: String) throws -> String {
        let start = try #require(text.range(of: from))
        let end = try #require(text.range(of: to, range: start.upperBound..<text.endIndex))
        return String(text[start.lowerBound..<end.lowerBound])
    }

    // MARK: - Cardio intervals

    @Test func intervalReviewOmitsWarmupBecauseProtocolsHaveBuiltInWarmup() throws {
        #expect(IntervalProtocolCatalog.option(id: "tabata").plan.phases.contains { $0.kind == .warmup })

        let setup = try watch("WatchCardioSetupView.swift")
        let review = try slice(setup, from: "private var intervalReviewContent",
                               to: "private func startButton")
        #expect(!review.contains("watch.cardio.interval.warmup"))
        #expect(!review.contains("Warm-up"))
        #expect(review.contains("watch.cardio.interval.change"))
        #expect(review.contains("startButton(title: \"Start\")"))
    }

    @Test func warmupAndIntervalWorkRestFacesStartAtTheTop() throws {
        let phase = try watch("WatchPhaseTimerView.swift")
        let bodyStart = try #require(phase.range(of: "var body: some View"))
        let timer = try #require(phase.range(of: "WatchMetricText(text: formatTime(remaining))",
                                            range: bodyStart.lowerBound..<phase.endIndex))
        let spacer = try #require(phase.range(of: "Spacer(minLength: 0)",
                                             range: bodyStart.lowerBound..<phase.endIndex))
        #expect(timer.lowerBound < spacer.lowerBound)

        let phases = try watch("WatchIntervalPhaseViews.swift")
        let timerFace = try slice(phases, from: "struct WatchIntervalPhaseTimerFace",
                                  to: "struct WatchIntervalWorkRestFace")
        let timerMetric = try #require(timerFace.range(of: "WatchMetricText(text: WatchIntervalTint.formatTime(runner.phaseRemaining))"))
        let timerSpacer = try #require(timerFace.range(of: "Spacer(minLength: 0)"))
        #expect(timerMetric.lowerBound < timerSpacer.lowerBound)

        let workRest = try slice(phases, from: "struct WatchIntervalWorkRestFace",
                                 to: "struct WatchIntervalControlsPage")
        let headline = try #require(workRest.range(of: "Text(phaseHeadline)"))
        let bottomSpacer = try #require(workRest.range(of: "Spacer(minLength: 0)"))
        #expect(headline.lowerBound < bottomSpacer.lowerBound)
        #expect(!workRest.contains("Spacer(minLength: 6)"))
        #expect(!workRest.contains("Color.clear"))
    }

    @Test func intervalWorkRestHasNoFloatingSkipButton() throws {
        let interval = try watch("WatchIntervalView.swift")
        #expect(!interval.contains("showsFloatingSkip"))
        #expect(!interval.contains("watchInterval.skip.floating"))
        #expect(!interval.contains("chevron.forward.2"))
        #expect(!interval.contains(".overlay(alignment: .topTrailing)"))
    }

    // MARK: - Cardio saved title

    @Test func cardioSavedTitlesLiveInTheTopLeftToolbar() throws {
        for name in ["WatchCardioSummaryView.swift", "WatchIntervalSummaryView.swift"] {
            let view = try watch(name)
            #expect(view.contains("private var savedTitle: String"), "\(name)")
            #expect(view.contains(".watchScreenTitle(ticker: savedTitle, showsBack: false)"), "\(name)")
            #expect(!view.contains("Text(savedTitle)"), "\(name)")
        }
    }

    // MARK: - Hot 26 photos

    @Test func hot26VariantsUseDistinctAuthenticBundledPhotos() throws {
        let catalog = try YogaCatalogLoader.loadBundled()
        let plans = YogaRoutinePlanBuilder.plans(catalog: catalog, locale: "en")
        let base = try #require(plans.first(where: { $0.id == "hot-26" }))
        let single = try #require(plans.first(where: { $0.id == "hot-26-single" }))
        let fast = try #require(plans.first(where: { $0.id == "hot-26-fast" }))

        var mediaIDs: [String] = []
        for plan in [base, single, fast] {
            let media = try #require(plan.coverMedia)
            let file = media.file
            #expect(!media.mediaID.isEmpty)
            mediaIDs.append(media.mediaID)
            var baseName = file
            if baseName.hasPrefix("thumbs/") { baseName.removeFirst("thumbs/".count) }
            if baseName.hasSuffix(".jpg") { baseName.removeLast(".jpg".count) }
            let watchPath = root().appendingPathComponent(
                "Cadence/Cadence Watch App Watch App/YogaImages/\(baseName).jpg")
            let phonePath = root().appendingPathComponent(
                "CadenceCore/Sources/CadenceYogaMedia/Resources/YogaMedia/thumbs/\(baseName).jpg")
            #expect(FileManager.default.fileExists(atPath: watchPath.path), "\(plan.id) watch photo")
            #expect(FileManager.default.fileExists(atPath: phonePath.path), "\(plan.id) phone photo")
        }
        #expect(Set(mediaIDs).count == 3)
    }

    // MARK: - Active yoga

    @Test func activeYogaUsesTickerSmallerTimerTopPhotoAndScrollableDetails() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(player.contains(".watchScreenTitle(alwaysTicker: navigationTitleText)"))
        #expect(player.contains(".watchScreenTitle(\"Complete\", showsBack: false)"))
        #expect(player.contains("WatchMetricText(text: timeText(runner.remainingSeconds),\n                                    baseSize: 24, minBaseSize: 20)"))
        #expect(!player.contains("baseSize: 28"))
        let active = try slice(player, from: "private var activePosePage",
                               to: "private func statusLine")
        #expect(!active.contains(".padding(.top, 4)"))
        #expect(active.contains(".padding(.top, 0)"))
        #expect(active.contains("WatchYogaPoseTextSections(pose: step.pose)"))
        #expect(!player.contains("infoPose"))
        #expect(!player.contains("WatchYogaFloatingButton("))
        #expect(!player.contains("watchYoga.info"))
        #expect(!player.contains("identifier: \"watchYoga.next\""))

        let type = try watch("WatchType.swift")
        #expect(type.contains("var minBaseSize: CGFloat = 30"))
        #expect(type.contains("max(minBaseSize, baseSize)"))

        let guide = try watch("WatchYogaPoseGuideView.swift")
        #expect(guide.contains("struct WatchYogaPoseTextSections: View"))
        #expect(guide.contains("WatchYogaPoseTextSections(pose: pose"))
        #expect(guide.contains("watch.yoga.guide.step."))
        #expect(guide.contains("watch.yoga.guide.breath"))
    }

    // MARK: - Universal toolbar ticker audit

    @Test func everyStatusRowToolbarTitleTickerScrollsWhenTooLong() throws {
        let chrome = try watch("WatchPageChrome.swift")
        #expect(chrome.contains("WatchAutoTickerTitle(source: .localized(key))"))
        #expect(chrome.contains("WatchAutoTickerTitle(source: .plain(text))"))

        let ticker = try watch("WatchTickerTitle.swift")
        #expect(ticker.contains("struct WatchAutoTickerTitle: View"))
        #expect(ticker.contains("TimelineView(.periodic"))
        #expect(ticker.contains("WatchTickerPresentation.offset"))
        #expect(ticker.contains(".clipped()"))
        #expect(!ticker.contains("lineLimit(1)\n                .accessibilityAddTraits(.isHeader)"))
    }
}
