import SwiftUI
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

extension RoutineDetailView {
    var routineCoverageSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    muscleCoverageExpanded.toggle()
                }
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    CadenceSectionHeader("Muscle coverage")
                    Spacer(minLength: 8)
                    Image(systemName: muscleCoverageExpanded ? "chevron.up" : "chevron.down")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CadenceTheme.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("routine.muscleCoverage.toggle")
            .accessibilityValue(muscleCoverageExpanded ? Text("Expanded") : Text("Collapsed"))
            if muscleCoverageExpanded {
                RoutineMuscleCoverageView(coverage: routineCoverage, showsHeader: false)
            }
        }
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
