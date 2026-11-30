import Testing
import Foundation
@testable import CadenceCore

struct CoachSaysTests {
    @Test func promptIsBoundedAndFactDriven() {
        let context = CoachSaysContext(
            surface: .strength,
            facts: ["Completed working sets: 4.", "Current exercise: Bench Press.",
                    "Next prescribed set: 8 reps at 60 kg."])
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("Bench Press"))
        #expect(prompt.contains("Next prescribed set: 8 reps at 60 kg."))
        #expect(prompt.contains("Every sentence must contain at least one concrete fact"))
        #expect(prompt.contains("markdown"))
        #expect(prompt.contains("420"))
        #expect(prompt.contains("medical"))
    }

    @Test func summaryPromptDemandsAnalysis() {
        let context = CoachSaysContext(
            surface: .summary,
            facts: ["Workout: Lift.", "Most sets: Bench Press with 4 sets."])
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("never say only that a session was completed"))
        #expect(prompt.contains("highest-volume exercise"))
        #expect(prompt.contains("one exact next-session target"))
    }

    @Test func sanitizerStripsLabelAndKeepsCopyPlainAndBounded() {
        let dirty = "**Coach says:** Great work!\nYou hit a PR. #KeepGoing `next set`"
        let clean = CoachSaysComposer.sanitized(dirty)
        #expect(clean == "Great work! You hit a PR. KeepGoing next set")
        #expect(!clean.localizedCaseInsensitiveContains("coach says"))
        #expect(clean.count <= CoachSaysComposer.maximumLength)
    }

    @Test func specificityGateRejectsGenericCopy() {
        #expect(CoachSaysComposer.isSpecific("Bench Press: 3 of 4 sets. Next set is 8 reps at 60 kg."))
        #expect(!CoachSaysComposer.isSpecific("Great work! Keep it up."))
        #expect(!CoachSaysComposer.isSpecific("One session completed. Stay consistent."))
        #expect(!CoachSaysComposer.isSpecific("Move to the next exercise."))
        #expect(!CoachSaysComposer.isSpecific(
            "You completed 12 sets. Complete the next phase to finish.",
            surface: .summary))
        #expect(CoachSaysComposer.isSpecific(
            "You completed 12 sets and 4,200 kg. Try 62.5 kg on Bench Press next session.",
            surface: .summary))
    }

    @Test func progressSurfaceDemandsSectionSpecificData() {
        let context = CoachSaysContext(
            surface: .progress,
            facts: ["Progress section: Consistency.", "Current streak: 3 days; longest streak: 9 days."])
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("Progress section: Consistency."))
        #expect(prompt.contains("name the lift/streak/test/PR/intensity"))
        #expect(prompt.contains("Never repeat a raw zero"))
    }

    @Test func generationTimeoutIsShortEnoughToBeHonest() {
        #expect(CoachSaysComposer.generationTimeout == .seconds(8))
    }

    @Test func cacheKeyChangesForLiveRefreshWithoutChangingFacts() {
        let a = CoachSaysContext(surface: .cardio, facts: ["Elapsed minutes: 1."],
                                 refreshKey: "0")
        let b = CoachSaysContext(surface: .cardio, facts: ["Elapsed minutes: 1."],
                                 refreshKey: "1")
        #expect(a.cacheKey != b.cacheKey)
    }

    @Test func equipmentInfoCountsAreCatalogDerived() {
        #expect(EquipmentCatalog.exerciseCount(for: "dumbbell") > 0)
        #expect(EquipmentCatalog.exerciseCount(for: "bench") > 0)
        #expect(EquipmentCatalog.exerciseCount(for: "not_an_item") == 0)
    }
}
