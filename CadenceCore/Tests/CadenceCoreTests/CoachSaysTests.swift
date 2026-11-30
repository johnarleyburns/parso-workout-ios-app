import Testing
import Foundation
@testable import CadenceCore

struct CoachSaysTests {
    @Test func promptIsBoundedAndFactDriven() {
        let context = CoachSaysContext(
            surface: .strength,
            facts: ["Completed working sets: 4.", "Current exercise: Bench Press."],
            fallback: "Four sets in. Keep the next rep clean.")
        let prompt = CoachSaysComposer.prompt(for: context)
        #expect(prompt.contains("Bench Press"))
        #expect(prompt.contains("Completed working sets: 4."))
        #expect(prompt.contains("No markdown"))
        #expect(prompt.contains("190"))
        #expect(prompt.contains("medical"))
    }

    @Test func sanitizerKeepsTwoLineCopyPlainAndBounded() {
        let dirty = "**Great work!**\nYou hit a PR. #KeepGoing `next set`"
        let clean = CoachSaysComposer.sanitized(dirty)
        #expect(clean == "Great work! You hit a PR. KeepGoing next set")
        #expect(clean.count <= CoachSaysComposer.maximumLength)
    }

    @Test func cacheKeyChangesForLiveRefreshWithoutChangingFacts() {
        let a = CoachSaysContext(surface: .cardio, facts: ["Elapsed minutes: 1."],
                                 fallback: "Keep going.", refreshKey: "0")
        let b = CoachSaysContext(surface: .cardio, facts: ["Elapsed minutes: 1."],
                                 fallback: "Keep going.", refreshKey: "1")
        #expect(a.cacheKey != b.cacheKey)
    }

    @Test func equipmentInfoCountsAreCatalogDerived() {
        #expect(EquipmentCatalog.exerciseCount(for: "dumbbell") > 0)
        #expect(EquipmentCatalog.exerciseCount(for: "bench") > 0)
        #expect(EquipmentCatalog.exerciseCount(for: "not_an_item") == 0)
    }
}
