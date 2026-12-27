import CadenceCore
import CadencePhoneFeatures
import Foundation
import Testing

/// The Recommended for You card keeps one height. Every kind of recommendation
/// has text for the room left, with shorter ones for when it does not fit.
struct HomeRecommendationCardTextTests {
    private func recommendation(_ choice: HomeRecommendationChoice, reason: String = "Why.",
                                sets: Int? = nil, intensity: HomeRecommendationIntensity? = nil,
                                rounds: Int? = nil, work: Int? = nil, muscles: [MuscleGroup] = [],
                                toGoal: Int? = nil) -> HomeRecommendation {
        HomeRecommendation(id: "t", choice: choice, title: "T", reason: reason, symbol: "s", sets: sets,
                           isOutdoor: false, timeOfDay: .morning, createdAt: Date(timeIntervalSince1970: 0),
                           intensity: intensity, intervalRounds: rounds, intervalWorkSeconds: work,
                           targetMuscleGroups: muscles, minutesToGoal: toGoal)
    }

    private func strength(_ names: [String]) -> HomeRecommendationChoice {
        .strength(routine: HomeStrengthRoutine(plan: WorkoutPlan(
            id: "p", name: "Coach's Pick", source: .coachSuggested, scheme: .strength,
            items: names.enumerated().map { PlanItem(id: $0, movement: $1, reps: 8, targetSets: 3) }),
            plannedSetTotal: names.count * 3))
    }

    @Test func strengthNamesItsExercisesAndShortensWholeNamesOnly() {
        let texts = HomeRecommendationCardText.fillers(for: recommendation(strength(["Back Squat", "Bench Press", "Pull-Up"])))
        #expect(texts == ["Back Squat · Bench Press · Pull-Up", "Back Squat · Bench Press +1", "Back Squat +2"])
    }

    @Test func aSingleExerciseShowsSetsAndMuscleInsteadOfItsNameAgain() {
        let texts = HomeRecommendationCardText.fillers(for: recommendation(strength(["Bench Press"]), muscles: [.chest]))
        #expect(texts == ["3 × 8 · \(MuscleGroup.chest.displayName)", MuscleGroup.chest.displayName, "3 × 8"])
    }

    @Test func cardioAndYogaSayHowFarTheWeeklyGoalIs() {
        let walk = HomeRecommendationCardText.fillers(for: recommendation(
            .cardio(type: .walk, indoor: true), intensity: .moderate, toGoal: 60))
        #expect(walk == ["Moderate · 60 min to your weekly goal", "60 min to your weekly goal", "Moderate"])
        let boxing = HomeRecommendationCardText.fillers(for: recommendation(
            .cardio(type: .boxing, indoor: true), intensity: .moderate, rounds: 6, work: 120, toGoal: 25))
        #expect(boxing.first == "6 × 2:00 · 25 min to your weekly goal")
        let yoga = HomeRecommendationCardText.fillers(for: recommendation(
            .yoga(flowName: "Evening flow", minutes: 20, poseCount: 6), intensity: .easy, toGoal: 20))
        #expect(yoga == ["20 min to your weekly goal"])
    }

    @Test func theRestShowsItsReasonAndThenSingleSentences() {
        for choice in [HomeRecommendationChoice.goalAchieved, .browse] {
            let texts = HomeRecommendationCardText.fillers(for: recommendation(choice, reason: "All goals are met. Review them."))
            #expect(texts == ["All goals are met. Review them.", "All goals are met.", "Review them."])
        }
    }

    @Test func theCardHoldsItsHeightAndNeverCutsTheText() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        let card = try String(contentsOf: root.appendingPathComponent(
            "Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift"), encoding: .utf8)
        #expect(card.contains(".homeHeroFilledHeight(dynamicTypeSize)"))
        #expect(card.contains("ViewThatFits(in: .vertical)"))
        #expect(card.contains("HomeRecommendationCardText.fillers(for: recommendation)"))
    }
}
