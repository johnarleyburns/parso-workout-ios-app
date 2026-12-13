import CadenceCore
import Foundation

/// Direct and indirect muscle roles for one movement. Values are canonicalized
/// before they reach the routine calculator.
public struct MovementMuscleRoles: Equatable, Sendable, Hashable {
    public let direct: Set<MuscleGroup>
    public let indirect: Set<MuscleGroup>

    public init(direct: [MuscleGroup], indirect: [MuscleGroup]) {
        let directSet = Set(direct)
        self.direct = directSet
        self.indirect = Set(indirect).subtracting(directSet)
    }
}

/// Whole-routine coverage assuming every prescribed set is completed. Direct
/// sets are counted once and indirect sets once; the map's colours distinguish
/// the roles without pretending an indirect set produced a full direct set.
public struct RoutineMuscleCoverage: Equatable, Sendable {
    public let directSets: [MuscleGroup: Int]
    public let indirectSets: [MuscleGroup: Int]
    public let directGroups: Set<MuscleGroup>
    public let indirectGroups: Set<MuscleGroup>
    public let totalSets: Int

    public init(directSets: [MuscleGroup: Int] = [:],
                indirectSets: [MuscleGroup: Int] = [:],
                totalSets: Int = 0) {
        self.directSets = directSets.filter { $0.value > 0 }
        self.indirectSets = indirectSets.filter { $0.value > 0 }
        self.directGroups = Set(self.directSets.keys)
        self.indirectGroups = Set(self.indirectSets.keys)
        self.totalSets = totalSets
    }

    public static func make(plan: WorkoutPlan,
                            roles: [String: MovementMuscleRoles]) -> RoutineMuscleCoverage {
        var direct: [MuscleGroup: Int] = [:]
        var indirect: [MuscleGroup: Int] = [:]
        var total = 0
        for item in plan.items {
            let sets = max(1, item.targetSets ?? 1)
            total += sets
            guard let role = roles[ExerciseLibrary.lookupKey(item.movement)] else { continue }
            for group in role.direct {
                direct[group, default: 0] += sets
            }
            for group in role.indirect {
                indirect[group, default: 0] += sets
            }
        }
        return RoutineMuscleCoverage(directSets: direct, indirectSets: indirect,
                                     totalSets: total)
    }

    public var orderedGroups: [MuscleGroup] {
        MuscleGroup.canonicalOrder.filter {
            (directSets[$0] ?? 0) > 0 || (indirectSets[$0] ?? 0) > 0
        }
    }
}

public extension ExerciseTemplate {
    var routineMuscleRoles: MovementMuscleRoles {
        let direct = directMuscles.isEmpty ? MuscleGroup.canonicalize(primaryMuscles) : directMuscles
        let indirect = indirectMuscles.isEmpty
            ? MuscleGroup.canonicalize(secondaryMuscles).filter { !direct.contains($0) }
            : indirectMuscles
        return MovementMuscleRoles(direct: direct, indirect: indirect)
    }
}

public extension Exercise {
    var routineMuscleRoles: MovementMuscleRoles {
        let direct = directMuscles.isEmpty ? MuscleGroup.canonicalize(primaryMuscles) : directMuscles
        let indirect = indirectMuscles.isEmpty
            ? MuscleGroup.canonicalize(secondaryMuscles).filter { !direct.contains($0) }
            : indirectMuscles
        return MovementMuscleRoles(direct: direct, indirect: indirect)
    }
}
