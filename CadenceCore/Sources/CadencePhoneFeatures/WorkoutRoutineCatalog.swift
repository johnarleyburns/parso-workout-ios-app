import Foundation
import CadenceCore

/// One evidence-annotated routine in the "Use a Workout Routine" picker.
/// The group keeps its citations next to the routines so the choice is never
/// presented as unexplained programming. Both the plans and the evidence come
/// from free-exercise-db++'s bundled routine library.
public struct WorkoutRoutineGroup: Identifiable, Sendable {
    public let info: RoutineInfo
    public let plans: [WorkoutPlan]

    public var id: String { info.id }

    public init(info: RoutineInfo, plans: [WorkoutPlan]) {
        self.info = info
        self.plans = plans
    }
}

/// Joins the evidence-annotated `RoutineLibrary` published by
/// free-exercise-db++ v1.21+ to the app's local `WorkoutPlan` values. The app
/// no longer authors its own routine summaries, citations, or plan lists: DB++
/// is the single source of truth, and every published plan ID stays stable
/// because it is persisted in `WorkoutSession.planKey`.
public enum WorkoutRoutineCatalog {
    public static let all: [WorkoutRoutineGroup] = StrengthRoutineLibrary.routines.compactMap { routine in
        let plans = routine.plans.compactMap { reference in
            StrengthRoutineLibrary.plan(for: reference.planId)
        }
        guard !plans.isEmpty, !routine.evidence.citations.isEmpty else { return nil }
        return WorkoutRoutineGroup(info: RoutineInfo(routine: routine), plans: plans)
    }

    public static func group(forPlanID planID: String) -> WorkoutRoutineGroup? {
        all.first { group in group.plans.contains { $0.id == planID } }
    }
}
