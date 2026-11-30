import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension HomeView {
    @ViewBuilder
    func homeNavigationDestinations<Content: View>(_ content: Content) -> some View {
        content
            .navigationDestination(for: HistorySummaryRoute.self) { route in
                HomeHistoryDestinationView(route: route, path: pathBinding)
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .settings: SettingsView()
                case .history: HistoryView(path: pathBinding)
                case .plannedWorkouts: PlannedWorkoutsListView()
                case .plannedWorkoutDetail(let id):
                    PlannedWorkoutDetailView(id: id, onStart: { record in
                        path = NavigationPath()
                        startScheduledWorkout(record)
                    })
                case .savedWorkouts:
                    TemplatesView(onStart: { plan in
                        path = NavigationPath()
                        handleEditorStart(plan)
                    })
                case .coach:
                    CoachInsightsView(
                        insights: coachInsights,
                        onFixCustomExercises: { path.append(HomeRoute.customExercises) },
                        onInsightAction: { handleInsightAction($0) })
                case .coachPreferences: CoachSchedulePreferencesView()
                case .workoutEditor(let plan):
                    WorkoutPlanEditor(plan: plan, onStart: { plan in
                        handleEditorStart(plan)
                        path = NavigationPath()
                    })
                case .customExercises: CustomExerciseListView()
                case .equipmentRestrictions: EquipmentRestrictionsView()
                case .runAssessment(let kind): AssessmentDetailView(kind: kind)
                }
            }
    }
}
