import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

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
                case .thisWeek: thisWeekDestination()
                case .whyWorkout: whyWorkoutDestination()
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

    @ViewBuilder
    private func thisWeekDestination() -> some View {
        ThisWeekDetailView(
            week: redesignedWeekDisplay,
            dashboard: dashboard,
            muscleHistory: cachedMuscleHistory,
            isLoading: !homeActivityReady,
            unit: settings.unit,
            setsPerMuscleGoal: settings.coachSchedulePreferences.weeklySetsPerMuscleGoal,
            onOpenMuscleBalance: {
                Haptics.selection()
                path = NavigationPath()
                rootTabSelection.wrappedValue = .progress
                // Progress is mounted lazily when the tab changes; defer the
                // deep-link notification until its navigation stack exists.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(80))
                    NotificationCenter.default.post(name: .cadenceShowProgressMuscles,
                                                    object: nil)
                }
            })
    }

    @ViewBuilder
    private func whyWorkoutDestination() -> some View {
        let presentation = displayedCoachProjection.presentation
        let planTitle = todaySuggestedPlan?.title
            .trimmingCharacters(in: .whitespacesAndNewlines)
        WhyWorkoutView(
            presentation: presentation,
            rationale: todaySuggestedPlan?.recommendationRationale,
            workoutTitle: planTitle?.isEmpty == false ? planTitle : nil,
            onStart: {
                path = NavigationPath()
                Task { @MainActor in
                    await Task.yield()
                    performHomeCoachPrimary(presentation)
                }
            })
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
