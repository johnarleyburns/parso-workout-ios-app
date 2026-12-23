import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Guards for the 2026-12-18 Yoga / Hot 26 field-test requirements (Y1–Y8).
struct WatchYogaFieldTest20261218Tests {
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

    @Test func hot26SingleAndFastPlansDeriveFromTheSharedBuilder() throws {
        let catalog = try YogaCatalogLoader.loadBundled()
        let plans = YogaRoutinePlanBuilder.plans(catalog: catalog, locale: "en")
        let base = try #require(plans.first(where: { $0.id == "hot-26" }))
        let single = try #require(plans.first(where: { $0.id == "hot-26-single" }))
        let fast = try #require(plans.first(where: { $0.id == "hot-26-fast" }))
        #expect(base.title == "Hot 26")
        #expect(single.title == "Hot 26 Single")
        #expect(fast.title == "Hot 26 Fast")

        let singleIDs = single.steps.map(\.pose.id)
        #expect(singleIDs.count == Set(singleIDs).count)
        let firstByPose = Dictionary(base.steps.map { ($0.pose.id, $0.holdSeconds) },
                                     uniquingKeysWith: { first, _ in first })
        #expect(single.steps.allSatisfy { firstByPose[$0.pose.id] == $0.holdSeconds })
        #expect(single.plannedDurationSeconds == single.steps.reduce(0) { $0 + $1.holdSeconds })
        #expect(single.plannedDurationSeconds < base.plannedDurationSeconds)

        #expect(fast.steps.map(\.pose.id) == singleIDs)
        for (singleStep, fastStep) in zip(single.steps, fast.steps) {
            #expect(fastStep.holdSeconds == max(1, singleStep.holdSeconds / 2))
        }
        #expect(fast.plannedDurationSeconds == fast.steps.reduce(0) { $0 + $1.holdSeconds })
        #expect(fast.plannedDurationSeconds < single.plannedDurationSeconds)

        let phone = try source("Cadence/Cadence/Features/Yoga/YogaHomeView.swift")
        #expect(phone.contains("YogaRoutinePlanBuilder.plans(catalog: catalog, locale: locale.identifier)"))
        let watchHome = try watch("WatchYogaHomeView.swift")
        #expect(watchHome.contains("YogaRoutinePlanBuilder.plans(catalog: catalog, locale: localeID)"))
    }

    @Test func watchPoseGuideHidesMediaFileInfoWhilePhoneShowsIt() throws {
        let guide = try watch("WatchYogaPoseGuideView.swift")
        #expect(!guide.contains("attribution"))
        #expect(!guide.contains("filePageURL"))
        #expect(!guide.contains("licenseURL"))
        let phoneInfo = try source("Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift")
        #expect(phoneInfo.contains("YogaImageAttributionSection("))
        #expect(phoneInfo.contains("media: pose.media.map { [$0] } ?? [])"))
        #expect(phoneInfo.contains("Image attribution"))
    }

    @Test func yogaRoutineDetailHasStartAtTopAndKeepsBottomStart() throws {
        let watchDetail = try watch("WatchYogaRoutineDetailView.swift")
        let top = try #require(watchDetail.range(of: "watch.yoga.start.top"))
        let steps = try #require(watchDetail.range(of: "ForEach(plan.steps)"))
        let bottom = try #require(watchDetail.range(of: "watch.yoga.start\""))
        #expect(top.lowerBound < steps.lowerBound)
        #expect(steps.lowerBound < bottom.lowerBound)

        let phoneDetail = try source("Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift")
        let phoneTop = try #require(phoneDetail.range(of: "yoga.startRoutine.top"))
        let phoneHero = try #require(phoneDetail.range(of: "if let media = plan.media"))
        let phoneBottom = try #require(phoneDetail.range(of: "yoga.startRoutine\""))
        #expect(phoneTop.lowerBound < phoneHero.lowerBound)
        #expect(phoneHero.lowerBound < phoneBottom.lowerBound)
    }

    @Test func activeYogaUsesPauseSummaryPagerAndInlineDetailsWithoutFloatingButtons() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(player.contains("TabView(selection: $page)"))
        #expect(player.contains("WatchYogaPauseSummaryView("))
        #expect(!player.contains("watchYoga.info"))
        #expect(!player.contains("identifier: \"watchYoga.next\""))
        #expect(!player.contains("openGuide()"))
        #expect(!player.contains("accessibilityHint(Text(\"Pauses the timer while the guide is open\"))"))
        #expect(!player.contains(".sheet(item: $infoPose)"))
        #expect(!player.contains("infoPose"))
        #expect(!player.contains("WatchYogaPoseGuideView(pose: pose, onBack:"))
        #expect(!player.contains("WatchYogaFloatingButton("))
        #expect(player.contains("WatchYogaPoseTextSections(pose: step.pose)"))

        let pause = try watch("WatchYogaPauseSummaryView.swift")
        #expect(pause.contains("watchYoga.pause"))
        #expect(pause.contains("watchYoga.resume"))
        #expect(pause.contains("watchYoga.paused.end"))
        #expect(pause.contains("watchYoga.summaryFace"))
    }

    @Test func activeYogaHidesDuplicatePoseNamesAndUsesSmallerTimer() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(!player.contains("poseNames"))
        #expect(!player.contains("Text(step.pose.sanskritName)"))
        let active = try #require(player.range(of: "private var activePosePage"))
        let activeEnd = try #require(player.range(of: "private func statusLine", range: active.upperBound..<player.endIndex))
        let activeBody = String(player[active.lowerBound..<activeEnd.lowerBound])
        #expect(!activeBody.contains("Text(step.pose.text(for: locale.identifier).name)"))
        #expect(player.contains("baseSize: 24, minBaseSize: 20"))
        #expect(!player.contains("baseSize: 28"))
        #expect(!player.contains("baseSize: 42"))
    }

    @Test func watchYogaRoutineAndPoseRowsUseConstantWidthFittedHeightImages() throws {
        let media = try watch("WatchYogaScaledThumbnail.swift")
        #expect(media.contains("width * image.size.height / max(CGFloat(1), image.size.width)"))
        #expect(media.contains("static let rowWidth: CGFloat = 64"))
        #expect(media.contains(".frame(width: width, height: height)"))

        let home = try watch("WatchYogaHomeView.swift")
        #expect(home.contains("WatchYogaScaledThumbnail(media: plan.coverMedia"))
        #expect(home.contains("WatchYogaScaledThumbnail(media: pose.media"))
        #expect(!home.contains(".frame(width: 62, height: 44)"))
        #expect(!home.contains(".frame(width: 52, height: 44)"))

        let detail = try watch("WatchYogaRoutineDetailView.swift")
        #expect(detail.contains("WatchYogaScaledThumbnail(media: step.pose.media"))
        #expect(!detail.contains(".frame(width: 48, height: 44)"))
    }
}
