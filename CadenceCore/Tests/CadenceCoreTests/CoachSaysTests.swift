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
        #expect(prompt.contains("SCREEN-SPECIFIC TASK:"))
        #expect(prompt.contains("live strength-workout screen"))
        #expect(prompt.contains("immediate next action"))
        #expect(prompt.contains("markdown"))
        #expect(prompt.contains("420"))
        #expect(prompt.contains("medical"))
    }

    @Test func eachSurfaceHasItsOwnTask() {
        let surfaces: [(CoachSaysSurface, String)] = [
            (.week, "weekly dashboard"),
            (.observations, "Observations supplied"),
            (.plan, "workout-plan editor"),
            (.strength, "live strength-workout screen"),
            (.cardio, "live cardio workout"),
            (.summary, "completed-workout summary"),
            (.progress, "Progress screen"),
        ]
        for (surface, expected) in surfaces {
            let prompt = CoachSaysComposer.prompt(for: CoachSaysContext(
                surface: surface,
                facts: ["Example fact: 4."]
            ))
            #expect(prompt.contains(expected))
        }
    }

    @Test func summaryPromptSeparatesReviewFromLiveCoaching() {
        let context = CoachSaysContext(
            surface: .summary,
            facts: ["Workout: Lift.", "Most sets: Bench Press with 4 sets."])
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("completed-workout summary"))
        #expect(prompt.contains("Do not give live-workout instructions"))
    }

    @Test func sanitizerStripsLabelAndKeepsCopyPlainAndBounded() {
        let dirty = "**Coach says:** Great work!\nYou hit a PR. #KeepGoing `next set`"
        let clean = CoachSaysComposer.sanitized(dirty)
        #expect(clean == "Great work! You hit a PR. KeepGoing next set")
        #expect(!clean.localizedCaseInsensitiveContains("coach says"))
        #expect(clean.count <= CoachSaysComposer.maximumLength)
    }

    @Test func specificityGateRejectsGenericCopy() {
        let facts = [
            "Current exercise: Bench Press.",
            "Next prescribed set: 8 reps at 60 kg.",
        ]
        #expect(CoachSaysComposer.isSpecific(
            "Bench Press: next set is 8 reps at 60 kg.",
            facts: facts))
        #expect(!CoachSaysComposer.isSpecific(
            "Great work! Keep it up.",
            facts: facts))
        #expect(!CoachSaysComposer.isSpecific(
            "Bench Press: 3 of 5 sets. Next set is 8 reps at 60 kg.",
            facts: facts))
        #expect(!CoachSaysComposer.isSpecific(
            "Try 70 kg for 8 reps on Bench Press.",
            facts: facts))
        #expect(!CoachSaysComposer.isSpecific(
            "Move to the next exercise.",
            facts: facts))
        #expect(!CoachSaysComposer.isSpecific(
            "You completed 12 sets. Complete the next phase to finish.",
            facts: ["Workout finished."],
            surface: .summary))
        #expect(CoachSaysComposer.isSpecific(
            "You completed 12 sets and 4,200 kg. Try 62.5 kg on Bench Press next session.",
            facts: ["12 sets", "4,200 kg", "62.5 kg Bench Press"],
            surface: .summary))
    }

    @Test func progressSurfaceDemandsSectionSpecificData() {
        let context = CoachSaysContext(
            surface: .progress,
            facts: ["Progress section: Consistency.", "Current streak: 3 days; longest streak: 9 days."])
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("Progress section: Consistency."))
        #expect(prompt.contains("Interpret the specific progress measure"))
        #expect(prompt.contains("Never describe a trend from a single measurement"))
    }

    @Test func generationTimeoutIsShortEnoughToBeHonest() {
        #expect(CoachSaysComposer.generationTimeout == .seconds(12))
    }

    @Test func specificityGateAcceptsGroundedCopyWithoutDigits() {
        let facts = ["No sets have been logged yet.", "First planned exercise: Bench Press."]
        #expect(CoachSaysComposer.isSpecific(
            "No sets have been logged yet. Bench Press is the first planned exercise.",
            facts: facts))
        #expect(!CoachSaysComposer.isSpecific(
            "Great work. Keep it up and move to the next exercise.",
            facts: facts))
    }

    @Test func everyPreviewReservesTheSameFourLines() {
        #expect(CoachSaysPreviewMetrics.lineLimit == 4)
    }

    @Test func cacheKeyChangesForLiveRefreshWithoutChangingFacts() {
        let a = CoachSaysContext(surface: .cardio, facts: ["Elapsed minutes: 1."],
                                 refreshKey: "0")
        let b = CoachSaysContext(surface: .cardio, facts: ["Elapsed minutes: 1."],
                                 refreshKey: "1")
        #expect(a.cacheKey != b.cacheKey)
    }

    @Test func liveCardioCacheKeyIgnoresPerSecondFactsUntilTheRefreshBucketChanges() {
        let first = CoachSaysContext(
            surface: .cardio,
            facts: ["Elapsed: 0:01.", "Distance: 0.01 km."],
            refreshKey: "0",
            cacheKeyUsesFacts: false)
        let laterInTheSameBucket = CoachSaysContext(
            surface: .cardio,
            facts: ["Elapsed: 0:29.", "Distance: 0.08 km."],
            refreshKey: "0",
            cacheKeyUsesFacts: false)
        let nextBucket = CoachSaysContext(
            surface: .cardio,
            facts: ["Elapsed: 0:30.", "Distance: 0.09 km."],
            refreshKey: "1",
            cacheKeyUsesFacts: false)
        #expect(first.cacheKey == laterInTheSameBucket.cacheKey)
        #expect(first.cacheKey != nextBucket.cacheKey)
    }

    @Test func homeHistoryRejectsCopyThatRepeatsTheSameVocabulary() {
        let facts = [
            "Current time of day: morning.",
            "Current local weather: 8\u{00B0}C, clear, cold. Outdoor workouts are suitable.",
            "Recommended next workout: Morning Walk.",
            "Why: Cardio is 60 minutes short of this week's target."
        ]
        let prompt = CoachSaysComposer.prompt(for: CoachSaysContext(
            surface: .homeHistory, facts: facts))
        #expect(prompt.contains("Avoid repeating"))
        #expect(prompt.contains("varied wording"))

        #expect(!CoachSaysComposer.isSpecific(
            "Morning at 8\u{00B0}C, clear, cold supports a morning walk this morning.",
            facts: facts,
            surface: .homeHistory))
        #expect(CoachSaysComposer.isSpecific(
            "It's 8\u{00B0}C, clear, and cold, so a brisk walk fits your usual routine this morning.",
            facts: facts,
            surface: .homeHistory))
    }

    @Test func homeHistoryRejectsContradictoryCurrentAndTypicalTime() {
        let facts = [
            "Current time of day: afternoon.",
            "Typical workout time from history: evening (34 recent workouts at this time).",
            "Recommended next workout: Evening Walk.",
        ]
        #expect(!CoachSaysComposer.isSpecific(
            "This afternoon, 34 recent sessions occurred in the evening.",
            facts: facts,
            surface: .homeHistory))
        #expect(!CoachSaysComposer.isSpecific(
            "This afternoon is when your 34 recent workouts took place in the evening.",
            facts: facts,
            surface: .homeHistory))
        #expect(CoachSaysComposer.isSpecific(
            "Your usual workout time is evening, and 34 recent workouts fit that habit.",
            facts: facts,
            surface: .homeHistory))
        let disambiguated = [
            "Current time of day: afternoon.",
            "Typical workout time from history: evening (34 recent workouts happened during the evening, not the current afternoon).",
        ]
        #expect(!CoachSaysComposer.isSpecific(
            "This afternoon, 34 recent sessions occurred in the evening.",
            facts: disambiguated,
            surface: .homeHistory))
    }

    @Test func equipmentInfoCountsAreCatalogDerived() {
        #expect(EquipmentCatalog.exerciseCount(for: "dumbbell") > 0)
        #expect(EquipmentCatalog.exerciseCount(for: "bench") > 0)
        #expect(EquipmentCatalog.exerciseCount(for: "not_an_item") == 0)
    }
}
