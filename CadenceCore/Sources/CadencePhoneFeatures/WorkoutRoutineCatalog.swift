import Foundation
import CadenceCore

/// One evidence-backed routine family in the "Use a Workout Routine" picker.
/// The group keeps its citations next to the routines so the choice is never
/// presented as unexplained programming.
public struct WorkoutRoutineGroup: Identifiable, Sendable {
    public let info: RoutineInfo
    public let plans: [WorkoutPlan]

    public var id: String { info.id }

    public init(info: RoutineInfo, plans: [WorkoutPlan]) {
        self.info = info
        self.plans = plans
    }
}

/// Joins the science-audited `RoutineInfoCatalog` to the built-in
/// `StrengthPresets`. free-exercise-db++ publishes plan schemas and examples,
/// not a cited routine catalog, so the shipped routines stay the app's own
/// evidence-backed presets: every group must resolve to at least one plan and
/// at least one citation, and every built-in routine must appear exactly once.
public enum WorkoutRoutineCatalog {
    private static let prefixesByGroup: [String: [String]] = [
        RoutineInfoCatalog.fiveByFive.groupName: ["preset-5x5"],
        RoutineInfoCatalog.fiveThreeOne.groupName: ["preset-531"],
        RoutineInfoCatalog.splits.groupName: [
            "preset-push", "preset-pull", "preset-legs", "preset-upper",
            "preset-lower", "preset-chest", "preset-back-bi",
        ],
        RoutineInfoCatalog.ppl.groupName: ["preset-ppl"],
        RoutineInfoCatalog.calisthenics.groupName: ["preset-cali"],
        RoutineInfoCatalog.olympic.groupName: ["preset-oly"],
        RoutineInfoCatalog.dup.groupName: ["preset-dup"],
        RoutineInfoCatalog.linearPeriodization.groupName: ["preset-lp"],
        RoutineInfoCatalog.clusterSets.groupName: ["preset-cluster"],
    ]

    public static let all: [WorkoutRoutineGroup] = RoutineInfoCatalog.all.compactMap { info in
        guard let prefixes = prefixesByGroup[info.groupName] else { return nil }
        let plans = StrengthPresets.all.filter { plan in
            prefixes.contains { plan.id.hasPrefix($0) }
        }
        guard !plans.isEmpty, !info.citations.isEmpty else { return nil }
        return WorkoutRoutineGroup(info: info, plans: plans)
    }

    public static func group(forPlanID planID: String) -> WorkoutRoutineGroup? {
        all.first { group in group.plans.contains { $0.id == planID } }
    }
}
