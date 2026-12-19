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
                case .coachInsightsSettings: SettingsCoachInsightsView()
                case .workoutEditor(let plan):
                    WorkoutPlanEditor(plan: plan, onStart: { plan in
                        handleEditorStart(plan)
                        path = NavigationPath()
                    })
                case .customExercises: CustomExerciseListView()
                case .equipmentRestrictions: EquipmentRestrictionsView()
                case .runAssessment(let kind): AssessmentDetailView(kind: kind)
                case .exerciseDetail(let id): ExerciseDetailScreenshotDestination(exerciseID: id)
                case .strengthSummary(let id):
                    HomeHistoryDestinationView(route: .strength(id), path: pathBinding)
                }
            }
    }
}


/// Resolves the screenshot-only exercise route inside its own SwiftData query,
/// so the navigation path never stores a model row.
struct ExerciseDetailScreenshotDestination: View {
    let exerciseID: UUID
    @Query private var exercises: [Exercise]

    var body: some View {
        if let exercise = exercises.first(where: { $0.id == exerciseID }) {
            ExerciseDetailView(
                exercise: exercise,
                screenshotSection: ScreenshotSupport.exerciseDetailSection)
        } else {
            ProgressView("Loading exercise…")
        }
    }
}
