import CadenceCore
import Foundation

/// A complete strength routine offered by Home's Recommended for You card.
/// It carries the exact plan that Start opens for review, so the card's
/// exercise list and the plan editor can never drift apart.
public struct HomeStrengthRoutine: Equatable, Hashable, Sendable {
    public let plan: WorkoutPlan
    public let plannedSetTotal: Int
    public let style: SuggestedWorkoutStyle

    public init(plan: WorkoutPlan, plannedSetTotal: Int,
                style: SuggestedWorkoutStyle = .personalized) {
        self.plan = plan
        self.plannedSetTotal = max(0, plannedSetTotal)
        self.style = style
    }

    public var title: String { plan.name }

    public var exerciseNames: [String] { plan.items.map(\.movement) }

    public var exerciseCount: Int { plan.items.count }

    public var exerciseSummary: String {
        exerciseNames.joined(separator: ", ")
    }

    /// Used only if the bundled catalog cannot build a routine. It is still a
    /// complete strength session rather than a single exercise alert.
    public static func fallback(preferredSets: Int,
                                goal: TrainingGoal) -> HomeStrengthRoutine {
        let movements = ["Back Squat", "Bench Press", "Seated Cable Row", "Overhead Press"]
        let sets = max(1, preferredSets)
        let reps = goal.firstPrescriptionReps
        let items = movements.enumerated().map { index, movement in
            PlanItem(id: index, movement: movement, reps: reps, targetSets: sets)
        }
        let plan = WorkoutPlan(
            id: "coach-suggested-fallback",
            name: SuggestedWorkoutStyle.personalized.planName,
            source: .coachSuggested,
            scheme: .strength,
            items: items)
        return HomeStrengthRoutine(
            plan: plan,
            plannedSetTotal: items.count * sets,
            style: .personalized)
    }
}
