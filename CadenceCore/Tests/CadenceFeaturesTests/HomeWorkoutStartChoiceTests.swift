import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

struct HomeWorkoutStartChoiceTests {
    @Test func quickLiftIsTheOnlyStrengthChoiceInTheWorkoutList() {
        #expect(HomeStrengthStartChoice.allCases.map(\.title) == ["Quick Lift", "Coach's Lift"])
        #expect(HomeWorkoutStartChoice.strengthChoices.map(\.title) == ["Quick Lift"])
        #expect(HomeWorkoutStartChoice.defaultChoice == .strength(.quick))
        #expect(HomeRecentCardioChoices.recent(["run", "run", "walk", "cycle", "swim"]) ==
                       ["run", "walk", "cycle"])
        #expect(HomeRecentCardioChoices.recent([String]()) == [])
    }
    @Test func unifiedPhoneAndWatchChoicesIncludeEveryWorkoutOnce() {
        let choices = HomeWorkoutStartChoice.allChoices
        #expect(choices.map(\.title) == [
            "Quick Lift", "Quick Cardio",
            "Run", "Walk", "Cycle", "Rowing", "Swim", "Elliptical", "Stairs", "Boxing", "Other",
            "Cardio for You"
        ])
        #expect(!choices.contains(.strength(.suggested)))
        #expect(!choices.contains(.cardio(.hiit)))
        #expect(Set(choices.map(\.id)).count == choices.count)
        for type in WorkoutType.allCases where type != .weights && type != .hiit {
            #expect(choices.contains(.cardio(type)))
        }
        #expect(!choices.contains(.cardio(.weights)))
        #expect(HomeWorkoutStartChoice.quickCardio.id == "cardio.quick")
        #expect(HomeWorkoutStartChoice.strength(.quick).id == "strength.quick")
        #expect(choices.allSatisfy { !$0.symbol.isEmpty })
    }

    @Test func recommendedCardioIsTitledCardioForYouWithAHeartAndComesLast() {
        let choices = HomeWorkoutStartChoice.allChoices
        #expect(choices.last == .suggestedCardio)
        #expect(HomeWorkoutStartChoice.suggestedCardio.title == "Cardio for You")
        #expect(HomeWorkoutStartChoice.suggestedCardio.symbol == "heart.fill")
        #expect(HomeWorkoutStartChoice.suggestedCardio.id == "cardio.suggested")
        #expect(HomeWorkoutStartChoice.cardio(.other).title == "Other")
    }

    @Test func everyChoiceRestoresFromPersistedSelection() throws {
        let defaults = InMemoryDefaultsStore()
        let key = HomeWorkoutStartChoice.selectionStorageKey
        for choice in HomeWorkoutStartChoice.allChoices {
            defaults.set(choice.id, forKey: key)
            let saved = try #require(defaults.string(forKey: key))
            #expect(HomeWorkoutStartChoice.restored(from: saved) == choice)
        }
    }

    @Test func missingOrRetiredStrengthSelectionUsesQuickLift() {
        for identifier in ["", "cardio.removedActivity", "strength.removedSource",
                           "strength.previous", "cardio.weights"] {
            #expect(HomeWorkoutStartChoice.restored(from: identifier) == .strength(.quick))
        }
    }

}
