import Foundation
import Testing
import CadencePhoneFeatures

struct DashboardLayoutPolicyTests {
    @Test func widthsFollowTheDashboardBreakpoints() {
        #expect(DashboardLayoutPolicy.resolve(availableWidth: 599, isAccessibilitySize: false).mode == .single)
        #expect(DashboardLayoutPolicy.resolve(availableWidth: 600, isAccessibilitySize: false).mode == .centered)
        #expect(DashboardLayoutPolicy.resolve(availableWidth: 839, isAccessibilitySize: false).mode == .centered)
        #expect(DashboardLayoutPolicy.resolve(availableWidth: 840, isAccessibilitySize: false).mode == .split)
        #expect(DashboardLayoutPolicy.resolve(availableWidth: 1366, isAccessibilitySize: false).mode == .cappedSplit)
    }

    @Test func centeredContentIsCappedAndSplitLeadingClamps() {
        let centered = DashboardLayoutPolicy.resolve(availableWidth: 839, isAccessibilitySize: false)
        #expect(centered.insideWidth <= DashboardLayoutPolicy.centeredMaxWidth)
        #expect(centered.columns == 1)

        let wide = DashboardLayoutPolicy.resolve(availableWidth: 1366, isAccessibilitySize: false)
        #expect(wide.insideWidth == DashboardLayoutPolicy.cappedInsideWidth)
        #expect(wide.leadingWidth == DashboardLayoutPolicy.maximumLeadingWidth)
        #expect(wide.detailWidth == 756)
        #expect(wide.columnGap == 24)
        #expect(wide.columns == 2)

        let split = DashboardLayoutPolicy.resolve(availableWidth: 840, isAccessibilitySize: false)
        #expect(split.leadingWidth == DashboardLayoutPolicy.minimumLeadingWidth)
        #expect((split.leadingWidth ?? 0) + (split.detailWidth ?? 0) + split.columnGap == split.insideWidth)
    }

    @Test func accessibilitySizesAlwaysCollapseToSingleColumn() {
        for width in [375.0, 599, 600, 839, 840, 1024, 1366] {
            let layout = DashboardLayoutPolicy.resolve(availableWidth: width, isAccessibilitySize: true)
            #expect(layout.mode == .single)
            #expect(layout.columns == 1)
            #expect(layout.leadingWidth == nil)
        }
    }

    @Test func allSixteenHeroCombinationsFollowPrecedence() {
        var seenKinds = Set<String>()
        for bits in 0..<16 {
            let resume = bits & 1 != 0
            let plan = bits & 2 != 0
            let recommendation = bits & 4 != 0
            let rest = bits & 8 != 0
            let kind = DashboardLayoutPolicy.heroKind(resume: resume, plan: plan,
                                                       recommendation: recommendation, rest: rest)
            seenKinds.insert(String(describing: kind))
            if resume { #expect(kind == .resume) }
            else if plan { #expect(kind == .plan) }
            else if recommendation { #expect(kind == .recommendation) }
            else if rest { #expect(kind == .rest) }
            else { #expect(kind == .none) }
        }
        #expect(seenKinds.count == 5)
    }

    @Test func scheduleOrderIsEarliestThenStableForEqualTimes() {
        let t1 = Date(timeIntervalSince1970: 1_000)
        let t2 = Date(timeIntervalSince1970: 2_000)
        let later = DashboardLayoutPolicy.ScheduledCandidate(id: "late", scheduledTime: t2)
        let firstEqual = DashboardLayoutPolicy.ScheduledCandidate(id: "a", scheduledTime: t1, order: 0)
        let secondEqual = DashboardLayoutPolicy.ScheduledCandidate(id: "b", scheduledTime: t1, order: 1)
        let ineligible = DashboardLayoutPolicy.ScheduledCandidate(id: "skip", scheduledTime: t1,
                                                                 order: -1, isEligibleToday: false)
        let selected = DashboardLayoutPolicy.selectHero(
            resume: false, scheduled: [later, secondEqual, ineligible, firstEqual],
            hasRecommendation: true, hasRestState: true)
        #expect(selected == .plan(id: "a"))
        #expect(DashboardLayoutPolicy.selectHero(resume: true, scheduled: [later],
                                                hasRecommendation: true, hasRestState: true) == .resume)
        #expect(DashboardLayoutPolicy.selectHero(resume: false, scheduled: [], hasRecommendation: true,
                                                hasRestState: true) == .recommendation)
        #expect(DashboardLayoutPolicy.selectHero(resume: false, scheduled: [], hasRecommendation: false,
                                                hasRestState: true) == .rest)
        #expect(DashboardLayoutPolicy.selectHero(resume: false, scheduled: [], hasRecommendation: false,
                                                hasRestState: false) == .none)
    }

    @Test func exactlyOneActiveDetailSurvivesRotationAndDeletion() {
        let ids = ["A", "B", "C"]
        #expect(DashboardLayoutPolicy.activeDetail(selected: "B", available: ids,
                                                   nonDestructive: ["A", "C"]) == "B")
        #expect(DashboardLayoutPolicy.activeDetail(selected: "Gone", available: ids,
                                                   nonDestructive: ["C"]) == "C")
        #expect(DashboardLayoutPolicy.activeDetail(selected: nil, available: ids,
                                                   nonDestructive: ["B", "C"]) == "B")
        #expect(DashboardLayoutPolicy.activeDetail(selected: nil, available: []) == nil)
    }
}
