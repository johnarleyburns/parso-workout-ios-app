import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExercisePickerView {
    @ViewBuilder
    func routeDestination(_ route: ExerciseDetailRoute) -> some View {
        switch route {
        case .exercise(let id):
            if let exercise = ExerciseCatalogSnapshot.exercise(id: id, in: context) {
                if isFind {
                    ExerciseDetailView(
                        exercise: exercise,
                        actionTitle: String(localized: "Add to workout"),
                        actionSystemImage: "plus",
                        onAddToWorkout: { addToWorkoutPlan = addToWorkoutDraft(for: exercise) })
                        .navigationTransition(.zoom(sourceID: id, in: searchTransition))
                } else {
                    ExerciseDetailView(exercise: exercise,
                                       actionTitle: action.detailActionTitle,
                                       actionSystemImage: action.detailActionSystemImage,
                                       onPick: { picked in
                        completion?(picked)
                        dismiss()
                    })
                    .navigationTransition(.zoom(sourceID: id, in: searchTransition))
                }
            } else {
                ContentUnavailableView(
                    "Exercise unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This exercise is no longer available in the local catalog. Return and try again."))
            }
        case .exerciseInfo(let movement):
            if let entry = catalog.entries.first(where: {
                $0.name.caseInsensitiveCompare(movement) == .orderedSame
            }), let exercise = ExerciseCatalogSnapshot.exercise(id: entry.id, in: context) {
                ExerciseDetailView(exercise: exercise)
            } else {
                ContentUnavailableView(
                    "Exercise unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This exercise is no longer available in the local catalog. Return and try again."))
            }
        case .routine(let planID):
            if let plan = StrengthRoutineLibrary.plan(for: planID) {
                routineDetail(plan)
            } else {
                ContentUnavailableView(
                    "Routine unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This routine is no longer available. Return and try again."))
            }
        case .customRoutine(let id):
            customRoutineDetail(id)
        }
    }

    func routineDetail(_ plan: WorkoutPlan) -> some View {
        RoutineDetailView(
            plan: plan,
            onStart: { plan, ladder in
                startRoutinePlan(editablePlan(plan, ladder: ladder))
            },
            onOpenExercise: { openRoutineExercise(named: $0) },
            onCopy: { copyRoutine(plan) })
    }

    /// Find's custom route observes the saved row so an edit made on the
    /// detail page is reflected immediately without leaving the screen.
    func customRoutineDetail(_ routineID: UUID) -> some View {
        CustomRoutineDetailView(
            routineID: routineID,
            onStart: { plan, ladder in
                startRoutinePlan(editablePlan(plan, ladder: ladder))
            },
            onOpenExercise: { openRoutineExercise(named: $0) },
            onEdit: { plan in
                routineEditor = .edit(routineID: routineID, plan: plan)
            })
    }

    func addToWorkoutDraft(for exercise: Exercise) -> EditablePlan {
        EditablePlan(
            title: String(localized: "Workout"),
            warmupMinutes: settings.warmupMinutes,
            cooldownMinutes: settings.cooldownMinutes,
            exercises: [EditableExercise(
                name: exercise.name,
                sets: [
                    EditableSet(targetReps: 8, targetWeight: nil),
                    EditableSet(targetReps: 8, targetWeight: nil),
                    EditableSet(targetReps: 8, targetWeight: nil)
                ],
                notes: "")])
    }

    func editablePlan(_ plan: WorkoutPlan, ladder: [Int]?) -> EditablePlan {
        .from(plan: plan, ladder: ladder, unit: settings.unit,
              warmupMinutes: settings.warmupMinutes,
              cooldownMinutes: settings.cooldownMinutes)
    }
}
