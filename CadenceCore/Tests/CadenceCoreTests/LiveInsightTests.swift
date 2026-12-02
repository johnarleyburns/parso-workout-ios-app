import Foundation
import Testing
import CadenceCore

struct LiveInsightTests {
    private func input(today: [LiveSet], last: [LiveSet] = [], best: Double? = nil, remaining: Int = 1)
        -> LiveInsightInput {
        .init(exerciseName: "Bench Press", unit: "kg", today: today, lastTime: last,
              priorBestE1RM: best, remainingSets: remaining)
    }
    private func top(_ i: LiveInsightInput) -> LiveInsight? {
        var l = LiveInsightLedger(); return l.pick(from: LiveInsightEngine.candidates(i))
    }

    @Test func newE1RMBeatsEverything() {
        let i = input(today: [.init(weight: 85, reps: 8)], last: [.init(weight: 80, reps: 8)], best: 100)
        #expect(top(i)?.kind == .e1rmPR)
    }
    @Test func loadUpNamesTheDelta() {
        let i = input(today: [.init(weight: 82.5, reps: 8)], last: [.init(weight: 80, reps: 8)], best: 200)
        #expect(top(i)?.kind == .loadUp)
        #expect(top(i)?.text.contains("2.5 kg more than last time") == true)
    }
    @Test func repsUpAtSameLoad() {
        let i = input(today: [.init(weight: 80, reps: 9)], last: [.init(weight: 80, reps: 8)], best: 200)
        #expect(top(i)?.kind == .repsUp)
    }
    @Test func fatigueDropNeedsThreeSetsAtOneLoadAndSetsRemaining() {
        let sets = [10, 9, 7].map { LiveSet(weight: 80, reps: $0) }
        #expect(top(input(today: sets, best: 200, remaining: 1))?.kind == .fatigueDrop)
        #expect(top(input(today: sets, best: 200, remaining: 0))?.kind != .fatigueDrop)
    }
    @Test func startOfExerciseRecapsLastTime() {
        let i = input(today: [], last: [.init(weight: 80, reps: 8), .init(weight: 80, reps: 7)])
        #expect(top(i)?.kind == .lastTimeRecap)
    }
    @Test func emptyAdHocSessionStillHasALine() {
        #expect(top(input(today: []))?.kind == .sessionStart)
    }
    @Test func thereIsAlwaysACandidateAndTheTallyChangesEverySet() {
        var a = input(today: [.init(weight: 80, reps: 8)], best: 200); a.sessionWorkingSets = 1; a.sessionVolume = 640
        var b = a; b.sessionWorkingSets = 2; b.sessionVolume = 1280
        var l = LiveInsightLedger()
        #expect(!LiveInsightEngine.candidates(a).isEmpty)
        let t1 = LiveInsightEngine.candidates(a).first { $0.kind == .sessionTally }
        let t2 = LiveInsightEngine.candidates(b).first { $0.kind == .sessionTally }
        #expect(t1?.text != t2?.text)
        #expect(l.pick(from: LiveInsightEngine.candidates(a)) != nil)
    }
    @Test func ledgerNeverRepeatsASentenceAndPenalisesRecentKinds() {
        var l = LiveInsightLedger()
        let c = LiveInsightEngine.candidates(
            input(today: [.init(weight: 85, reps: 8)], last: [.init(weight: 80, reps: 8)], best: 100))
        let first = l.pick(from: c)
        let second = l.pick(from: c)
        #expect(first?.kind == .e1rmPR)
        #expect(second?.kind != .e1rmPR)
        #expect(l.pick(from: [first!]) == nil)
    }
    @Test func guardRejectsInventedNumbersAndFiller() {
        let fact = "Set 2 of Bench Press: 82.5 kg, 2.5 kg more than last time."
        #expect(CoachTextGuard.isGrounded("Set 2 went up 2.5 kg to 82.5 kg.", against: fact))
        #expect(!CoachTextGuard.isGrounded("Set 2 went up 5 kg to 82.5 kg.", against: fact))
        #expect(!CoachTextGuard.isGrounded("Great work on 82.5 kg!", against: fact))
        #expect(!CoachTextGuard.isGrounded("", against: fact))
    }

    @Test func everyNonFactualTopicResolvesToARegisteredCitation() {
        for topic in [LiveInsight.Topic.progressiveOverload, .restBetweenSets, .weeklyVolume] {
            #expect(!topic.citationIds.isEmpty, "\(topic) must cite science")
            for id in topic.citationIds {
                #expect(CitationRegistry.citation(forId: id) != nil, "missing citation \(id)")
            }
        }
        #expect(LiveInsight.Topic.none.citationIds.isEmpty)
    }

    @Test func engineUsesTheUsersOneRepMaxFormula() {
        // Same set and previous best, different formulas: the e1RM line must
        // follow the user's selected formula rather than a separate guess.
        let epley = LiveInsightInput(exerciseName: "Bench Press", unit: "kg",
                                     today: [.init(weight: 80, reps: 8)],
                                     priorBestE1RM: 90, formula: .epley)
        let brzycki = LiveInsightInput(exerciseName: "Bench Press", unit: "kg",
                                       today: [.init(weight: 80, reps: 8)],
                                       priorBestE1RM: 90, formula: .brzycki)
        let a = LiveInsightEngine.candidates(epley).first { $0.kind == .e1rmPR }?.text
        let b = LiveInsightEngine.candidates(brzycki).first { $0.kind == .e1rmPR }?.text
        #expect(a != nil)
        #expect(b != nil)
        #expect(a != b)
    }

    @Test func builderConvertsUnitsAndKeepsOnlyPreSessionHistory() {
        let sessionDate = Date(timeIntervalSince1970: 10_000)
        let before = SetSample(weight: 100, reps: 5, date: sessionDate.addingTimeInterval(-60))
        let current = SetSample(weight: 200, reps: 5, date: sessionDate.addingTimeInterval(60))
        let input = LiveInsightInputBuilder.make(
            exerciseName: "Bench Press", unit: .pounds,
            today: [SetSample(weight: 50, reps: 8)],
            lastTime: [SetSample(weight: 45, reps: 8)],
            priorSamples: [before, current],
            sessionDate: sessionDate,
            pendingOwnerSets: 2,
            primaryMuscle: .chest,
            weeklyMuscleSets: [.chest: 5.4],
            workoutsThisWeek: 3,
            sessionWorkingSets: 4,
            sessionVolumeKg: 1000,
            formula: .epley)
        #expect(abs((input.today.first?.weight ?? 0) - WorkoutMath.display(50, in: .pounds)) < 0.01)
        #expect(abs((input.lastTime.first?.weight ?? 0) - WorkoutMath.display(45, in: .pounds)) < 0.01)
        // 100 kg × 5 is the pre-session best; the 200 kg set after the session
        // began must not inflate the live PR baseline.
        #expect(abs((input.priorBestE1RM ?? 0) - WorkoutMath.display(
            AssessmentMath.e1RM(weight: 100, reps: 5), in: .pounds)) < 0.01)
        #expect(input.weeklyMuscle?.done == 5)
        #expect(input.weeklyMuscle?.target == LiveInsightInputBuilder.weeklyTarget)
        #expect(input.remainingSets == 2)
        #expect(input.workoutsThisWeek == 3)
        #expect(input.sessionWorkingSets == 4)
        #expect(abs(input.sessionVolume - WorkoutMath.display(1000, in: .pounds)) < 0.01)
    }

    @Test func builderAlwaysReturnsAUsableInputEvenWhenEmpty() {
        let input = LiveInsightInputBuilder.make(
            exerciseName: "  ", unit: .kilograms, today: [], lastTime: [],
            priorSamples: [], sessionDate: Date(), pendingOwnerSets: 0,
            primaryMuscle: nil, weeklyMuscleSets: [:], workoutsThisWeek: 0,
            sessionWorkingSets: 0, sessionVolumeKg: 0, formula: .epley)
        #expect(input.exerciseName == "Workout")
        #expect(!LiveInsightEngine.candidates(input).isEmpty)
    }

    @Test func liveInsightSourceStaysFoundationOnly() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let source = try String(contentsOf: root.appendingPathComponent(
            "CadenceCore/Sources/CadenceCore/LiveInsight.swift"), encoding: .utf8)
        for banned in ["import SwiftUI", "import FoundationModels", "URLSession", "import UIKit"] {
            #expect(!source.contains(banned), "LiveInsight must stay headless: \(banned)")
        }
    }
}
