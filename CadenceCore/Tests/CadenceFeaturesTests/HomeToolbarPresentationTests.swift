import Testing
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeToolbarPresentationTests {
    @Test func overflowMenuIsRemovedAndSavedWorkoutsIsGone() {
        #expect(HomeToolbarPresentation.menu == [.settings])
        #expect(HomeToolbarPresentation.menu.map(\.accessibilityIdentifier) == ["home.settings"])
        #expect(!HomeMenuDestination.allCases.map(\.rawValue).contains("savedWorkouts"))
        #expect(!HomeToolbarPresentation.menu.map(\.rawValue).contains("history"))
    }

    @Test func strengthAndCardioAreNoLongerTabBarItems() {
        #expect(HomeToolbarPresentation.tabs == [.workout, .progress, .find])
        #expect(!HomeToolbarPresentation.tabs.map(\.rawValue).contains("strength"))
        #expect(!HomeToolbarPresentation.tabs.map(\.rawValue).contains("cardio"))
    }

    @Test func supporterBadgeIsLeadingOnly() {
        let supporter = HomeHeaderPresentation(isSupporter: true)
        #expect(supporter.leadingItems == [.supporterBadge])
        #expect(HomeHeaderPresentation(isSupporter: false).leadingItems.isEmpty)
        // The badge is never a trailing/menu item.
        #expect(!supporter.menuItems.map(\.rawValue).contains("supporterBadge"))
    }

    @Test func menuOnlyContainsSettingsAfterOverflowRemoval() {
        #expect(HomeToolbarPresentation.menu == [.settings])
    }

    @Test func visibleTabsCoverEveryRemainingTabExactlyOnce() {
        #expect(Set(HomeToolbarPresentation.tabs) == Set(RootTabItem.allCases))
    }
}
