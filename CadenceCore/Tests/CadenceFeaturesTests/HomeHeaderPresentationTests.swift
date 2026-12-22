import Testing
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeHeaderPresentationTests {
    @Test func supporterProducesAchievementBadge() throws {
        let badge = try #require(HomeHeaderPresentation(isSupporter: true).supporterBadge)
        #expect(badge.text == "Supporter")
        #expect(badge.accessibilityLabel == "Supporter")
        #expect(badge.systemImage == "heart.fill")
        #expect(badge.tint == .achievement)
        #expect(badge.accessibilityIdentifier == "home.supporterBadge")
    }

    @Test func nonSupporterHasNoBadge() {
        #expect(HomeHeaderPresentation(isSupporter: false).supporterBadge == nil)
    }

    @Test func supporterCanHideTheBadgeFromSettings() {
        #expect(HomeHeaderPresentation(isSupporter: true, showSupporterBadge: false).supporterBadge == nil)
        #expect(HomeHeaderPresentation(isSupporter: true, showSupporterBadge: true).supporterBadge != nil)
    }

    @Test func supporterBadgeLeadsAndTheActionsAreTrailing() {
        let supporter = HomeHeaderPresentation(isSupporter: true)
        #expect(supporter.leadingItems == [.supporterBadge])
        #expect(supporter.menuItems == [
            .routines, .yoga, .savedWorkouts, .thisWeek, .fillGaps, .easyOptions, .settings
        ])
        #expect(!supporter.menuItems.map(\.rawValue).contains("history"))
        #expect(HomeHeaderPresentation(isSupporter: false).leadingItems.isEmpty)
    }
}
