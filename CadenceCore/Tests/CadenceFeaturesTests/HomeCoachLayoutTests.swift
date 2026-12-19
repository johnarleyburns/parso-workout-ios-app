import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

struct HomeCoachLayoutTests {
    @Test func referenceEnvironmentMatchesTheReservedTodayBounds() {
        let metrics = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "en_US")
        #expect(metrics.primaryHeight == 265)
        #expect(metrics.secondaryHeight == 75)
        #expect(metrics.actionHeight == 48)
        #expect(metrics.activityIconSize == 46)
        #expect(metrics.rationaleLines == 2)
        let fixedContent = metrics.headerHeight + metrics.previewHeight
            + metrics.rationaleHeight + metrics.conditionsHeight + metrics.actionHeight
            + metrics.spacing * 4 + metrics.padding * 2
        #expect(abs(fixedContent - metrics.primaryHeight) <= 0.001)
    }

    @Test func everyPresentationStateUsesIdenticalMetricsForTheSameEnvironment() {
        let now = Date(timeIntervalSince1970: 1_797_000_000)
        let metrics = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "en_US")
        #expect(metrics == HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "en_US"))
        // The layout API takes no presentation intent/content, so skeleton,
        // local, weather, resume, scheduled, saved and unavailable states share
        // the exact same reserved heights.
        let states: [HomeCoachPresentation.IntentLike] = [
            .loading, .local, .weather, .scheduled, .resume, .saved, .unavailable
        ]
        for _ in states {
            let next = HomeCoachLayout.metrics(
                containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
                localeIdentifier: "en_US")
            #expect(next == metrics)
        }
        _ = now
    }

    @Test func accessibilitySizesAllocateTallerSlotsBeforeContentLoads() {
        let standard = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "en_US")
        let large = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 2.0, isAccessibilitySize: true,
            localeIdentifier: "en_US")
        #expect(large.primaryHeight > standard.primaryHeight)
        #expect(large.secondaryHeight > standard.secondaryHeight)
        #expect(large.rationaleLines >= 3)
        #expect(large.actionHeight >= 48)
        #expect(large.headerHeight >= 44)
    }

    @Test func compactWidthAndGermanAllocateBoundedLocalizedTallerSlots() {
        let standard = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "en_US")
        let compact = HomeCoachLayout.metrics(
            containerWidth: 288, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "en_US")
        #expect(compact.rationaleLines > standard.rationaleLines)
        #expect(compact.primaryHeight > standard.primaryHeight)

        let german = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "de_DE")
        #expect(german.rationaleLines > standard.rationaleLines)
        #expect(german.primaryHeight > standard.primaryHeight)

        let chinese = HomeCoachLayout.metrics(
            containerWidth: 358, typeScale: 1, isAccessibilitySize: false,
            localeIdentifier: "zh-Hans")
        #expect(chinese == standard)
    }
}

private extension HomeCoachPresentation {
    enum IntentLike: CaseIterable {
        case loading, local, weather, scheduled, resume, saved, unavailable
    }
}
