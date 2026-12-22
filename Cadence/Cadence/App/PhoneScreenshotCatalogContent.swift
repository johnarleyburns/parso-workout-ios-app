#if DEBUG
import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private enum PhoneScreenshotGroup {
    case root, home, calendar, train, cardio, coachProgress, settings, yoga
}

@MainActor
struct PhoneScreenshotCatalogContent: View {
    let screen: PhoneScreenshotScreen
    let fixtures: PhoneScreenshotFixtures
    @Environment(AppSettings.self) var settings
    @Environment(AppModel.self) var model
    @Environment(ActiveWorkoutModel.self) var active
    @Environment(ContributionCoordinator.self) var contributions
    @Environment(\.modelContext) var context

    @ViewBuilder
    var body: some View {
        switch group {
        case .root: rootScreens
        case .home: homeScreens
        case .calendar: calendarScreens
        case .train: trainScreens
        case .cardio: cardioScreens
        case .coachProgress: coachProgressScreens
        case .settings: settingsScreens
        case .yoga: yogaScreens
        }
    }

    private var group: PhoneScreenshotGroup {
        switch screen {
        case .rootTabView, .weekSurfaceView, .adaptiveProgressRoot,
             .adaptiveSessionRoot, .warmupPhaseCover, .guidedPhaseOverlay:
            return .root
        case .homeView, .thisWeekDetailView, .whyWorkoutView,
             .strengthView, .cardioWeekView, .homeMuscleDetailSheet,
             .homeRecommendationDetailSheet, .recommendationRationaleSheet,
             .readinessCheckInView, .recoveryOptionsView, .muscleGroupQuickStartView,
             .plannedWorkoutsListView, .plannedWorkoutDetailView,
             .homeHistoryDestinationView, .missingWorkoutRouteView,
             .exerciseDetailScreenshotDestination, .preWorkoutCountdownView,
             .preWorkoutHRView, .repSchemePicker, .customRepEditor,
             .suggestExerciseView, .suggestedExerciseInfoView,
             .suggestedCardioPreviewView, .workoutPlanEditor,
             .workoutSettingsSheet, .repSchemeSheet, .cardioTypePickerView:
            return .home
        case .calendarView, .calendarScheduleFlowView, .calendarStrengthPickerView,
             .calendarYogaPickerView, .calendarCardioPickerView,
             .calendarEditScheduleView:
            return .calendar
        case .strengthStartView, .strengthSetCardSurface, .strengthRestSurface,
             .strengthOptionsSheet, .strengthPlanSheet, .strengthSetsSheet,
             .strengthAddExerciseSheet, .strengthPlatesSheet, .strengthHowToSheet,
             .strengthKeypadSheet, .strengthLastTimeSheet,
             .strengthRemoveConfirmationSheet, .strengthFinishSheet,
             .sessionView, .workoutSummaryView, .sessionInlineEditorSheet,
             .inlineSetEditorView, .exercisePickerView, .exerciseSwapView,
             .findExercisesView, .exerciseDetailView, .templatesView,
             .templateEditorView, .customExerciseEditView,
             .customRoutineEditorView, .customRoutineDetailView,
             .routineDetailView, .routineInfoSheet, .routineExerciseInfoSheet,
             .quickLiftRoutineView, .routineBuilderStartChoiceView,
             .logStrengthEntryView, .previousWorkoutPicker, .workoutOptionsSheet,
             .workoutRoutinePicker, .liveWorkoutVolumeSummary:
            return .train
        case .cardioDetailView, .cardioAllActivitiesView, .cardioGoalPickerView,
             .hrConnectView, .cardioGoalSheet, .logWorkoutPicker, .logCardioView,
             .otherCardioEntryView, .intervalPickerView, .intervalInfoView,
             .outdoorCardioView, .recordCardioView, .swimRecordView,
             .timerCardioSetupView, .intervalSetupView, .intervalView:
            return .cardio
        case .coachInsightsView, .coachAlternativesView,
             .coachSchedulePreferencesView, .coachSourcesView,
             .citationDetailView, .coachResearchUpdatesView,
             .coachMethodologyView, .coachAboutView, .coachSaysStatusView,
             .coachSaysDetailSheet, .settingsCoachInsightsView,
             .trainingProgressView, .progressAnalyticsView,
             .progStrengthDetailView, .progRecordsDetailView,
             .progConsistencyDetailView, .progVolumeDetailView,
             .progMusclesDetailView, .progTestsDetailView,
             .exerciseProgressView, .muscleCoverageFullListView, .historyView,
             .testsView, .assessmentDetailView, .recordAssessmentView:
            return .coachProgress
        case .settingsView, .platesAndBarSettingsView, .settingsAdvancedView, .transparencyCenterView,
             .backupRestoreCenterView, .exportView, .importView, .aboutView,
             .contributionSupportView, .customExerciseListView,
             .excludedExercisesView, .exerciseSuggestionExclusionSheet,
             .equipmentRestrictionsView, .equipmentRestrictionInfoSheet,
             .weeklyGoalsView, .cardioIntensitySettingsView,
             .cardioIntensityScienceView, .hRMSettingsView, .healthPrimingView:
            return .settings
        case .yogaStartView, .yogaHomeView, .yogaRoutineDetailView, .customYogaRoutineDetailView,
             .yogaRoutinePlayerView, .yogaSessionSummaryView,
             .yogaRoutineBuilderView, .yogaRoutineBuilderStartChoiceView,
             .yogaPosePickerView, .yogaRoutineInfoView, .yogaPoseInfoView,
             .customYogaPoseEditView:
            return .yoga
        }
    }
}
#endif
