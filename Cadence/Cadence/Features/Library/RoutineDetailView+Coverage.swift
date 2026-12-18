import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

extension RoutineDetailView {
    var routineCoverageSection: some View {
        RoutineMuscleCoverageView(coverage: routineCoverage)
    }

    private var routineCoverage: RoutineMuscleCoverage {
        var roles: [String: MovementMuscleRoles] = [:]
        for name in plan.movementNames {
            if let role = muscleRoles(for: name) {
                roles[ExerciseLibrary.lookupKey(name)] = role
            }
        }
        return .make(plan: plan, roles: roles)
    }

    func customExercise(for movement: String) -> Exercise? {
        customExercises.first {
            $0.name.caseInsensitiveCompare(movement) == .orderedSame
        }
    }

    func muscleRoles(for movement: String) -> MovementMuscleRoles? {
        if let template = ExerciseLibrary.template(matching: movement) {
            return template.routineMuscleRoles
        }
        return customExercise(for: movement)?.routineMuscleRoles
    }
}
