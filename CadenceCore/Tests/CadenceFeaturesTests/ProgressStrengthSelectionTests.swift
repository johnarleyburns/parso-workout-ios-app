import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

struct ProgressStrengthSelectionTests {
    @Test func defaultsUseCanonicalPowerLiftsAndTotal() {
        #expect(ProgressStrengthSelection().selectedNames
                       == ["Bench Press", "Back Squat", "Deadlift", "Total"])
    }

    @Test func customSelectionPersistsAndRoundTrips() {
        let defaults = InMemoryDefaultsStore()
        let selection = ProgressStrengthSelection(selectedNames: ["Bench Press", "Overhead Press"])
        selection.persist(defaults: defaults)

        #expect(ProgressStrengthSelection.persisted(defaults: defaults) == selection)
    }

    @Test func legacySquatPreferenceMigratesToBackSquat() {
        let defaults = InMemoryDefaultsStore()
        defaults.set(try! JSONEncoder().encode(["Squat", "Deadlift"]),
                     forKey: ProgressStrengthSelection.persistenceKey)

        #expect(ProgressStrengthSelection.persisted(defaults: defaults).selectedNames
                       == ["Back Squat", "Deadlift"])
    }

    @Test func legacyCombinedPreferenceMigratesToTotal() {
        let defaults = InMemoryDefaultsStore()
        defaults.set(try! JSONEncoder().encode(["Bench Press", "Combined"]),
                     forKey: ProgressStrengthSelection.persistenceKey)

        #expect(ProgressStrengthSelection.persisted(defaults: defaults).selectedNames
                       == ["Bench Press", "Total"])
    }

    @Test func pickerIncludesEmptyDefaultLiftsSoTheyCanBeRemoved() {
        let names = ProgressStrengthSelection.pickerNames(
            defaults: ProgressStrengthSelection.defaultNames,
            available: ["Clean & Jerk", "Snatch", "Total"],
            empty: ["Bench Press", "Back Squat", "Deadlift"])
        #expect(names == ["Total", "Bench Press", "Back Squat", "Deadlift"])
        var selection = ProgressStrengthSelection()
        selection.toggle("Deadlift")
        #expect(!selection.selectedNames.contains("Deadlift"))
        #expect(selection.selectedNames.contains("Bench Press"))
    }
}
