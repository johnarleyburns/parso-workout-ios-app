import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
#if canImport(SwiftData)
import SwiftData
#endif

/// Watch field bugfix regressions: completion prompt gating, single-lifter
/// labels, compact set-card chip, completion actions, and the time-based left
/// workout page.
struct WatchReleaseBugfixTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    @Test func setCardLifterShowsOnlyTheCurrentLifter() {
        let card = WatchSetCardBuilder.make(
            exerciseName: "Bench Press",
            plannedWorkingSets: [PlannedSetPrescription(targetReps: 8)],
            completedWorkingSets: 0,
            currentWeightKg: 60,
            currentReps: 8,
            prefillWeightKg: 60,
            prefillReps: 8,
            lastTime: nil,
            unit: .kilograms,
            lifter: "Me",
            nextLifter: "Partner 2",
            effortText: nil,
            isWarmup: false)
        #expect(card.lifterText == "Me")
    }

    @Test func controlsTimeShowsElapsedAndOptionalRemaining() {
        let plain = WatchStrengthControlsTimePresentation.make(elapsed: 65)
        #expect(plain.elapsedText == "1:05")
        #expect(plain.remainingText == nil)
        #expect(plain.remainingSeconds == nil)

        let timed = WatchStrengthControlsTimePresentation.make(
            elapsed: 125, plannedDurationSeconds: 600)
        #expect(timed.elapsedText == "2:05")
        #expect(timed.remainingText == "7:55")
        #expect(timed.remainingSeconds == 475)

        let overtime = WatchStrengthControlsTimePresentation.make(
            elapsed: 700, plannedDurationSeconds: 600)
        #expect(overtime.remainingText == "0:00")

        let long = WatchStrengthControlsTimePresentation.make(
            elapsed: 3_725, plannedDurationSeconds: 5_400)
        #expect(long.elapsedText == "1:02:05")
        #expect(long.remainingText == "27:55")
    }

    @Test func watchViewsMatchTheFieldFixes() throws {
        let keypad = try watch("WatchSetKeypadView.swift")
        let chipStart = try #require(keypad.range(of: "if let lifter = card.lifterText"))
        let chipEnd = try #require(keypad.range(of: "fields(card)", range: chipStart.upperBound..<keypad.endIndex))
        let chip = String(keypad[chipStart.lowerBound..<chipEnd.lowerBound])
        #expect(chip.contains("WatchSetEntryPresentation.lifterChipMinHeight"))
        #expect(!chip.contains("minHeight: 44"))
        #expect(!keypad.contains("· then"))

        let rest = try watch("WatchRestView.swift")
        #expect(!rest.contains("Next ·"))
        #expect(rest.contains("model.currentPerformerName"))

        let view = try watch("WatchStrengthView.swift")
        let alertStart = try #require(view.range(of: ".alert(\"Workout complete\""))
        let alertTail = String(view[alertStart.lowerBound...])
        let messageStart = try #require(alertTail.range(of: "} message:"))
        let alert = String(alertTail[..<messageStart.lowerBound])
        #expect(alert.contains("Button(\"Add exercise\")"))
        #expect(alert.contains("Button(\"Dismiss\", role: .cancel)"))
        #expect(!alert.contains("Button(\"Finish workout\")"))
        #expect(!alert.contains("Button(\"Keep going\""))

        let pages = try watch("WatchStrengthPages.swift")
        #expect(pages.contains("WatchStrengthControlsTimePresentation"))
        #expect(pages.contains("watchStrength.elapsed"))
        #expect(pages.contains("Time remaining"))
        #expect(pages.contains("watchStrength.remaining"))
        #expect(pages.contains("watchStrength.pause"))
        #expect(pages.contains("watchStrength.finish"))
        #expect(pages.contains("watchStrength.partners"))
        #expect(!pages.contains("WatchLiveSummaryPresentation"))
        #expect(!pages.contains("legend("))
        #expect(!pages.contains("ring(progress:"))
        #expect(!pages.contains("GeometryReader"))
    }

    @Test func chipTakesLessThanAFullControlRow() {
        #expect(WatchSetEntryPresentation.lifterChipMinHeight < 44)
    }

    #if canImport(SwiftData)
    @Test @MainActor func threeSetLastExerciseDoesNotPromptAfterOneSetWithZeroRestHandOff() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let m = WatchStrengthFlowModel(context: context, unit: .kilograms,
                                       cooldownDefault: 0, restDefault: 0)
        m.start(title: "Strength", plannedExerciseNames: ["Last Press"],
                repLadder: [8, 8, 8], createSession: true)
        m.addPartner(named: "Partner 1")
        let ex = try #require(m.exerciseList.first?.exercise)
        m.startLogSet(for: ex)
        for turn in 0..<6 {
            #expect(m.logSet() != nil)
            if turn < 5 {
                #expect(!m.allExercisesCompletePrompt,
                        "completion prompt fired after turn \(turn + 1) of 6")
            }
        }
        #expect(m.allExercisesCompletePrompt)
    }

    @Test @MainActor func completionWaitsForAllPartnersAcrossAllExercises() throws {
        let container = try CadenceStore.makeModelContainer(inMemory: true)
        let context = ModelContext(container)
        _ = try WorkoutRepository.seedStarterLibraryIfNeeded(context)
        let m = WatchStrengthFlowModel(context: context, unit: .kilograms,
                                       cooldownDefault: 0, restDefault: 0)
        m.start(title: "Strength", plannedExerciseNames: ["Press", "Row"],
                repLadder: [5], createSession: true)
        m.addPartner(named: "Partner 1")
        let exercises = m.exerciseList.map(\.exercise)
        #expect(exercises.count == 2)
        m.startLogSet(for: exercises[0])
        for turn in 0..<4 {
            #expect(m.logSet() != nil)
            if turn < 3 {
                #expect(!m.allExercisesCompletePrompt,
                        "prompt fired before every partner finished every exercise")
            }
        }
        #expect(m.allExercisesCompletePrompt)
    }
    #endif
}
