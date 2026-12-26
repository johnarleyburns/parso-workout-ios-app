import Foundation
import CadenceCore
import CadenceFeatures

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

/// The headings Strength routines are listed under.
public enum WorkoutRoutineStyle: String, CaseIterable, Sendable {
    case powerlifting, olympic, calisthenics, bodybuilding, other

    /// Maps the category free-exercise-db++ publishes with each routine.
    public init(category: String?) {
        switch category {
        case "beginner_strength", "periodized_strength", "autoregulation", "power": self = .powerlifting
        case "olympic_weightlifting": self = .olympic
        case "bodyweight": self = .calisthenics
        case "hypertrophy_split": self = .bodybuilding
        default: self = .other
        }
    }

    public var title: String {
        switch self {
        case .powerlifting: String(localized: "Powerlifting", bundle: FeatureLocalization.bundle)
        case .olympic: String(localized: "Olympic Lifting", bundle: FeatureLocalization.bundle)
        case .calisthenics: String(localized: "Calisthenics", bundle: FeatureLocalization.bundle)
        case .bodybuilding: String(localized: "Bodybuilding", bundle: FeatureLocalization.bundle)
        case .other: String(localized: "Other", bundle: FeatureLocalization.bundle)
        }
    }
}

public struct WorkoutRoutineSection: Identifiable, Sendable {
    public let style: WorkoutRoutineStyle
    public let plans: [WorkoutPlan]
    public var id: String { style.rawValue }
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

    /// The library by training style, each style once, in a fixed order.
    public static let sections: [WorkoutRoutineSection] = WorkoutRoutineStyle.allCases.compactMap { style in
        let plans = all.filter { WorkoutRoutineStyle(category: $0.info.category) == style }.flatMap(\.plans)
        return plans.isEmpty ? nil : WorkoutRoutineSection(style: style, plans: plans)
    }

    public static func group(forPlanID planID: String) -> WorkoutRoutineGroup? {
        all.first { group in group.plans.contains { $0.id == planID } }
    }
}
