import Foundation
import Testing

/// §7 catalog and localization checks. Static inspection proves renderer
/// presence and catalog completeness; it does not prove rendered layout.
struct CatalogLocalizationTests {
    private struct Entry {
        let id: String
        let symbol: String
        let path: String
    }

    private static let entries: [Entry] = [
        Entry(id: "W001", symbol: "HRSettingsView", path: "Cadence/Cadence Watch App Watch App/WatchLiveViews.swift"),
        Entry(id: "W002", symbol: "LiveHRView", path: "Cadence/Cadence Watch App Watch App/WatchLiveViews.swift"),
        Entry(id: "W003", symbol: "WatchAboutView", path: "Cadence/Cadence Watch App Watch App/WatchAboutView.swift"),
        Entry(id: "W004", symbol: "WatchAddExercisePicker", path: "Cadence/Cadence Watch App Watch App/WatchAddExercisePicker.swift"),
        Entry(id: "W005", symbol: "WatchAddExercisePreview", path: "Cadence/Cadence Watch App Watch App/WatchAddExerciseSubviews.swift"),
        Entry(id: "W006", symbol: "WatchAddExerciseView", path: "Cadence/Cadence Watch App Watch App/WatchAddExerciseView.swift"),
        Entry(id: "W007", symbol: "WatchAllCardioPicker", path: "Cadence/Cadence Watch App Watch App/WatchHomeChoiceRows.swift"),
        Entry(id: "W008", symbol: "WatchBasicWorkoutFallbackView", path: "Cadence/Cadence Watch App Watch App/WatchPlannedAndBasicViews.swift"),
        Entry(id: "W009", symbol: "WatchCardioControlsView", path: "Cadence/Cadence Watch App Watch App/WatchCardioControlsView.swift"),
        Entry(id: "W010", symbol: "WatchCardioPickerView", path: "Cadence/Cadence Watch App Watch App/WatchSettingsView.swift"),
        Entry(id: "W011", symbol: "WatchCardioSessionView", path: "Cadence/Cadence Watch App Watch App/WatchCardioSessionView.swift"),
        Entry(id: "W012", symbol: "WatchCardioSetupView", path: "Cadence/Cadence Watch App Watch App/WatchCardioSetupView.swift"),
        Entry(id: "W013", symbol: "WatchCardioSuggestReviewView", path: "Cadence/Cadence Watch App Watch App/WatchCardioSuggestReviewView.swift"),
        Entry(id: "W014", symbol: "WatchCardioSummaryView", path: "Cadence/Cadence Watch App Watch App/WatchCardioSummaryView.swift"),
        Entry(id: "W015", symbol: "WatchCardioView", path: "Cadence/Cadence Watch App Watch App/WatchCardioView.swift"),
        Entry(id: "W016", symbol: "WatchCitationCard", path: "Cadence/Cadence Watch App Watch App/WatchKitComponents.swift"),
        Entry(id: "W017", symbol: "WatchCoolDownView", path: "Cadence/Cadence Watch App Watch App/WatchCoolDownView.swift"),
        Entry(id: "W018", symbol: "WatchCustomExerciseForm", path: "Cadence/Cadence Watch App Watch App/WatchAddExerciseSubviews.swift"),
        Entry(id: "W019", symbol: "WatchHealthAuthorizationView", path: "Cadence/Cadence Watch App Watch App/WatchHealthAuthorizationView.swift"),
        Entry(id: "W020", symbol: "WatchHeartPage", path: "Cadence/Cadence Watch App Watch App/WatchStrengthPages.swift"),
        Entry(id: "W021", symbol: "WatchHistoricalWorkoutSummaryView", path: "Cadence/Cadence Watch App Watch App/WatchWorkoutSummaryViews.swift"),
        Entry(id: "W022", symbol: "WatchHomeSuggestedStrengthView", path: "Cadence/Cadence Watch App Watch App/WatchHomeSuggestedStrengthView.swift"),
        Entry(id: "W023", symbol: "WatchIntervalInfoView", path: "Cadence/Cadence Watch App Watch App/WatchIntervalPickerView.swift"),
        Entry(id: "W024", symbol: "WatchIntervalPickerView", path: "Cadence/Cadence Watch App Watch App/WatchIntervalPickerView.swift"),
        Entry(id: "W025", symbol: "WatchIntervalSetupView", path: "Cadence/Cadence Watch App Watch App/WatchIntervalSetupView.swift"),
        Entry(id: "W026", symbol: "WatchIntervalView", path: "Cadence/Cadence Watch App Watch App/WatchIntervalView.swift"),
        Entry(id: "W027", symbol: "WatchLiftWhyView", path: "Cadence/Cadence Watch App Watch App/WatchLiftWhyView.swift"),
        Entry(id: "W028", symbol: "WatchMuscleCoverageView", path: "Cadence/Cadence Watch App Watch App/WatchMuscleCoverageView.swift"),
        Entry(id: "W029", symbol: "WatchMyWorkoutDestination", path: "Cadence/Cadence Watch App Watch App/WatchWorkoutSummaryViews.swift"),
        Entry(id: "W030", symbol: "WatchMyWorkoutsView", path: "Cadence/Cadence Watch App Watch App/WatchMyWorkoutsView.swift"),
        Entry(id: "W031", symbol: "WatchPartnersView", path: "Cadence/Cadence Watch App Watch App/WatchPartnersView.swift"),
        Entry(id: "W032", symbol: "WatchPhaseTimerView", path: "Cadence/Cadence Watch App Watch App/WatchPhaseTimerView.swift"),
        Entry(id: "W033", symbol: "WatchPhoneWorkoutView", path: "Cadence/Cadence Watch App Watch App/WatchPhoneWorkoutView.swift"),
        Entry(id: "W034", symbol: "WatchPlannedWorkoutDetailView", path: "Cadence/Cadence Watch App Watch App/WatchPlannedAndBasicViews.swift"),
        Entry(id: "W035", symbol: "WatchPreviewAddExerciseView", path: "Cadence/Cadence Watch App Watch App/WatchPreviewAddExerciseView.swift"),
        Entry(id: "W036", symbol: "WatchPreviewPartnerPicker", path: "Cadence/Cadence Watch App Watch App/WatchStrengthPreviewPickers.swift"),
        Entry(id: "W037", symbol: "WatchPreviewRepPicker", path: "Cadence/Cadence Watch App Watch App/WatchStrengthPreviewPickers.swift"),
        Entry(id: "W038", symbol: "WatchPreviewRestPicker", path: "Cadence/Cadence Watch App Watch App/WatchStrengthPreviewPickers.swift"),
        Entry(id: "W039", symbol: "WatchPreviousDetailView", path: "Cadence/Cadence Watch App Watch App/WatchLiftSourceViews.swift"),
        Entry(id: "W040", symbol: "WatchPreviousListView", path: "Cadence/Cadence Watch App Watch App/WatchLiftSourceViews.swift"),
        Entry(id: "W041", symbol: "WatchQuickCardioStartView", path: "Cadence/Cadence Watch App Watch App/WatchHomeStartControls.swift"),
        Entry(id: "W042", symbol: "WatchRPEPickerSheet", path: "Cadence/Cadence Watch App Watch App/WatchRPEPickerSheet.swift"),
        Entry(id: "W043", symbol: "WatchRestView", path: "Cadence/Cadence Watch App Watch App/WatchRestView.swift"),
        Entry(id: "W044", symbol: "WatchRootView", path: "Cadence/Cadence Watch App Watch App/WatchRootView.swift"),
        Entry(id: "W045", symbol: "WatchSetKeypadView", path: "Cadence/Cadence Watch App Watch App/WatchSetKeypadView.swift"),
        Entry(id: "W046", symbol: "WatchSettingsView", path: "Cadence/Cadence Watch App Watch App/WatchSettingsView.swift"),
        Entry(id: "W047", symbol: "WatchStoreRecoveryView", path: "Cadence/Cadence Watch App Watch App/Cadence_Watch_AppApp.swift"),
        Entry(id: "W048", symbol: "WatchStrengthControlsPage", path: "Cadence/Cadence Watch App Watch App/WatchStrengthPages.swift"),
        Entry(id: "W049", symbol: "WatchStrengthHomeView", path: "Cadence/Cadence Watch App Watch App/WatchStrengthHomeView.swift"),
        Entry(id: "W050", symbol: "WatchStrengthPreview", path: "Cadence/Cadence Watch App Watch App/WatchStrengthPreview.swift"),
        Entry(id: "W051", symbol: "WatchStrengthReviewView", path: "Cadence/Cadence Watch App Watch App/WatchStrengthReviewView.swift"),
        Entry(id: "W052", symbol: "WatchStrengthSummaryView", path: "Cadence/Cadence Watch App Watch App/WatchStrengthSummaryView.swift"),
        Entry(id: "W053", symbol: "WatchStrengthView", path: "Cadence/Cadence Watch App Watch App/WatchStrengthView.swift"),
        Entry(id: "W054", symbol: "WatchSuggestedExerciseInfoView", path: "Cadence/Cadence Watch App Watch App/WatchSuggestedExerciseInfoView.swift"),
        Entry(id: "W055", symbol: "WatchSuggestedExerciseView", path: "Cadence/Cadence Watch App Watch App/WatchSuggestedExerciseView.swift"),
        Entry(id: "W056", symbol: "WatchSwimHelpView", path: "Cadence/Cadence Watch App Watch App/WatchSwimHelpView.swift"),
        Entry(id: "W057", symbol: "WatchUnitsView", path: "Cadence/Cadence Watch App Watch App/WatchUnitsView.swift"),
        Entry(id: "W058", symbol: "WatchWarmUpView", path: "Cadence/Cadence Watch App Watch App/WatchWarmUpView.swift"),
        Entry(id: "W059", symbol: "WatchWeekView", path: "Cadence/Cadence Watch App Watch App/WatchWeekView.swift"),
        Entry(id: "W060", symbol: "WatchYogaHomeView", path: "Cadence/Cadence Watch App Watch App/WatchYogaHomeView.swift"),
        Entry(id: "W061", symbol: "WatchYogaRoutineDetailView", path: "Cadence/Cadence Watch App Watch App/WatchYogaRoutineDetailView.swift"),
        Entry(id: "W062", symbol: "WatchYogaRoutinePlayerView", path: "Cadence/Cadence Watch App Watch App/WatchYogaRoutinePlayerView.swift"),
        Entry(id: "W063", symbol: "WatchYogaSummaryView", path: "Cadence/Cadence Watch App Watch App/WatchYogaSummaryView.swift"),
        Entry(id: "P001", symbol: "AboutView", path: "Cadence/Cadence/Features/Settings/AboutView.swift"),
        Entry(id: "P002", symbol: "AdaptiveProgressRoot", path: "Cadence/Cadence/Shared/AdaptiveAwardLayouts.swift"),
        Entry(id: "P003", symbol: "AdaptiveSessionRoot", path: "Cadence/Cadence/Shared/AdaptiveAwardLayouts.swift"),
        Entry(id: "P004", symbol: "AssessmentDetailView", path: "Cadence/Cadence/Features/Plan/AssessmentDetailView.swift"),
        Entry(id: "P005", symbol: "BackupRestoreCenterView", path: "Cadence/Cadence/Features/Settings/BackupRestoreCenterView.swift"),
        Entry(id: "P006", symbol: "CalendarCardioPickerView", path: "Cadence/Cadence/Features/Calendar/CalendarCardioPickerView.swift"),
        Entry(id: "P007", symbol: "CalendarEditScheduleView", path: "Cadence/Cadence/Features/Calendar/CalendarEditScheduleView.swift"),
        Entry(id: "P008", symbol: "CalendarScheduleFlowView", path: "Cadence/Cadence/Features/Calendar/CalendarScheduleFlowView.swift"),
        Entry(id: "P009", symbol: "CalendarStrengthPickerView", path: "Cadence/Cadence/Features/Calendar/CalendarStrengthPickerView.swift"),
        Entry(id: "P010", symbol: "CalendarView", path: "Cadence/Cadence/Features/Calendar/CalendarView.swift"),
        Entry(id: "P011", symbol: "CalendarYogaPickerView", path: "Cadence/Cadence/Features/Calendar/CalendarYogaPickerView.swift"),
        Entry(id: "P012", symbol: "CardioDetailView", path: "Cadence/Cadence/Features/Cardio/CardioDetailView.swift"),
        Entry(id: "P013", symbol: "CardioGoalSheet", path: "Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift"),
        Entry(id: "P014", symbol: "CardioIntensityScienceView", path: "Cadence/Cadence/Features/Settings/SettingsCoachAndCardioViews.swift"),
        Entry(id: "P015", symbol: "CardioIntensitySettingsView", path: "Cadence/Cadence/Features/Settings/SettingsCoachAndCardioViews.swift"),
        Entry(id: "P016", symbol: "CardioTypePickerView", path: "Cadence/Cadence/Features/Home/CardioTypePickerView.swift"),
        Entry(id: "P017", symbol: "CardioWeekView", path: "Cadence/Cadence/Features/Home/ThisWeekView.swift"),
        Entry(id: "P018", symbol: "CitationDetailView", path: "Cadence/Cadence/Features/Coach/CitationDetailView.swift"),
        Entry(id: "P019", symbol: "CoachAboutView", path: "Cadence/Cadence/Features/Coach/CoachAboutView.swift"),
        Entry(id: "P020", symbol: "CoachAlternativesView", path: "Cadence/Cadence/Features/Coach/CoachAlternativesView.swift"),
        Entry(id: "P021", symbol: "CoachInsightsView", path: "Cadence/Cadence/Features/Coach/CoachInsightsView.swift"),
        Entry(id: "P022", symbol: "CoachMethodologyView", path: "Cadence/Cadence/Features/Coach/CoachMethodologyView.swift"),
        Entry(id: "P023", symbol: "CoachResearchUpdatesView", path: "Cadence/Cadence/Features/Coach/CoachResearchUpdatesView.swift"),
        Entry(id: "P024", symbol: "CoachSaysDetailSheet", path: "Cadence/Cadence/Features/Shared/CoachSaysView.swift"),
        Entry(id: "P025", symbol: "CoachSaysStatusView", path: "Cadence/Cadence/Features/Shared/CoachSaysStatusView.swift"),
        Entry(id: "P026", symbol: "CoachSchedulePreferencesView", path: "Cadence/Cadence/Features/Coach/CoachSchedulePreferencesView.swift"),
        Entry(id: "P027", symbol: "CoachSourcesView", path: "Cadence/Cadence/Features/Coach/CoachSourcesView.swift"),
        Entry(id: "P028", symbol: "ContributionSupportView", path: "Cadence/Cadence/Features/Settings/ContributionSupportView.swift"),
        Entry(id: "P029", symbol: "CustomExerciseEditView", path: "Cadence/Cadence/Features/Train/CustomExerciseEditView.swift"),
        Entry(id: "P030", symbol: "CustomExerciseListView", path: "Cadence/Cadence/Features/Settings/CustomExerciseListView.swift"),
        Entry(id: "P031", symbol: "CustomRepEditor", path: "Cadence/Cadence/Features/Home/RepSchemePicker.swift"),
        Entry(id: "P032", symbol: "CustomRoutineDetailView", path: "Cadence/Cadence/Features/Library/CustomRoutineDetailView.swift"),
        Entry(id: "P033", symbol: "CustomRoutineEditorView", path: "Cadence/Cadence/Features/Train/CustomRoutineEditorView.swift"),
        Entry(id: "P034", symbol: "CustomYogaPoseEditView", path: "Cadence/Cadence/Features/Yoga/CustomYogaPoseEditView.swift"),
        Entry(id: "P035", symbol: "CustomYogaRoutineDetailView", path: "Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift"),
        Entry(id: "P036", symbol: "EquipmentRestrictionInfoSheet", path: "Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift"),
        Entry(id: "P037", symbol: "EquipmentRestrictionsView", path: "Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift"),
        Entry(id: "P038", symbol: "ExcludedExercisesView", path: "Cadence/Cadence/Features/Settings/ExerciseSuggestionExclusionViews.swift"),
        Entry(id: "P039", symbol: "ExerciseDetailScreenshotDestination", path: "Cadence/Cadence/Features/Home/HomeView+DashboardRoutes.swift"),
        Entry(id: "P040", symbol: "ExerciseDetailView", path: "Cadence/Cadence/Features/Train/ExerciseDetailView.swift"),
        Entry(id: "P041", symbol: "ExercisePickerView", path: "Cadence/Cadence/Features/Train/ExercisePickerView.swift"),
        Entry(id: "P042", symbol: "ExerciseProgressView", path: "Cadence/Cadence/Features/Progress/ExerciseProgressView.swift"),
        Entry(id: "P043", symbol: "ExerciseSuggestionExclusionSheet", path: "Cadence/Cadence/Features/Settings/ExerciseSuggestionExclusionViews.swift"),
        Entry(id: "P044", symbol: "ExerciseSwapView", path: "Cadence/Cadence/Features/Train/ExerciseSwapView.swift"),
        Entry(id: "P045", symbol: "ExportView", path: "Cadence/Cadence/Features/Settings/ExportView.swift"),
        Entry(id: "P046", symbol: "FindExercisesView", path: "Cadence/Cadence/Features/Train/FindExercisesView.swift"),
        Entry(id: "P047", symbol: "GuidedPhaseOverlay", path: "Cadence/Cadence/Features/Shared/GuidedPhaseOverlay.swift"),
        Entry(id: "P048", symbol: "HRMSettingsView", path: "Cadence/Cadence/Features/Settings/HRMSettingsView.swift"),
        Entry(id: "P049", symbol: "HealthPrimingView", path: "Cadence/Cadence/Features/Settings/HealthPrimingView.swift"),
        Entry(id: "P050", symbol: "HistoryView", path: "Cadence/Cadence/Features/History/HistoryView.swift"),
        Entry(id: "P051", symbol: "HomeHistoryDestinationView", path: "Cadence/Cadence/Features/Home/HomeRouting.swift"),
        Entry(id: "P052", symbol: "HomeMuscleDetailSheet", path: "Cadence/Cadence/Features/Home/HomeMuscleHistory.swift"),
        Entry(id: "P053", symbol: "HomeRecommendationDetailSheet", path: "Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift"),
        Entry(id: "P054", symbol: "HomeView", path: "Cadence/Cadence/Features/Home/HomeView.swift"),
        Entry(id: "P055", symbol: "ImportView", path: "Cadence/Cadence/Features/Settings/ImportView.swift"),
        Entry(id: "P056", symbol: "InlineSetEditorView", path: "Cadence/Cadence/Features/Train/InlineSetEditorView.swift"),
        Entry(id: "P057", symbol: "IntervalInfoView", path: "Cadence/Cadence/Features/Cardio/IntervalInfoView.swift"),
        Entry(id: "P058", symbol: "IntervalPickerView", path: "Cadence/Cadence/Features/Cardio/CardioModeSelectionView.swift"),
        Entry(id: "P059", symbol: "IntervalSetupView", path: "Cadence/Cadence/Features/Intervals/IntervalSetupView.swift"),
        Entry(id: "P060", symbol: "IntervalView", path: "Cadence/Cadence/Features/Intervals/IntervalView.swift"),
        Entry(id: "P061", symbol: "LiveWorkoutVolumeSummary", path: "Cadence/Cadence/Features/Train/LiveWorkoutVolumeSummary.swift"),
        Entry(id: "P062", symbol: "LogCardioView", path: "Cadence/Cadence/Features/Cardio/CardioLogViews.swift"),
        Entry(id: "P063", symbol: "LogStrengthEntryView", path: "Cadence/Cadence/Features/Train/LogStrengthViews.swift"),
        Entry(id: "P064", symbol: "LogWorkoutPicker", path: "Cadence/Cadence/Features/Cardio/CardioLogViews.swift"),
        Entry(id: "P065", symbol: "MissingWorkoutRouteView", path: "Cadence/Cadence/Features/Home/HomeRouting.swift"),
        Entry(id: "P066", symbol: "MuscleCoverageFullListView", path: "Cadence/Cadence/Features/Progress/ProgressMuscleCoverageView.swift"),
        Entry(id: "P067", symbol: "MuscleGroupQuickStartView", path: "Cadence/Cadence/Features/Home/MuscleGroupQuickStartView.swift"),
        Entry(id: "P068", symbol: "OtherCardioEntryView", path: "Cadence/Cadence/Features/Cardio/CardioLogViews.swift"),
        Entry(id: "P069", symbol: "OutdoorCardioView", path: "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift"),
        Entry(id: "P070", symbol: "PlannedWorkoutDetailView", path: "Cadence/Cadence/Features/Home/HomeRouting.swift"),
        Entry(id: "P071", symbol: "PlannedWorkoutsListView", path: "Cadence/Cadence/Features/Home/PlannedWorkoutsSection.swift"),
        Entry(id: "P072", symbol: "PreWorkoutCountdownView", path: "Cadence/Cadence/Features/Home/PreWorkoutCountdownView.swift"),
        Entry(id: "P073", symbol: "PreWorkoutHRView", path: "Cadence/Cadence/Features/Shared/PreWorkoutHRView.swift"),
        Entry(id: "P074", symbol: "PreviousWorkoutPicker", path: "Cadence/Cadence/Features/Train/SessionView.swift"),
        Entry(id: "P075", symbol: "ProgressAnalyticsView", path: "Cadence/Cadence/Features/Progress/ProgressView.swift"),
        Entry(id: "P076", symbol: "QuickLiftRoutineView", path: "Cadence/Cadence/Features/Train/QuickLiftRoutineView.swift"),
        Entry(id: "P077", symbol: "ReadinessCheckInView", path: "Cadence/Cadence/Features/Home/ReadinessCheckInView.swift"),
        Entry(id: "P078", symbol: "RecommendationRationaleSheet", path: "Cadence/Cadence/Features/Home/RecommendationRationaleView.swift"),
        Entry(id: "P079", symbol: "RecordAssessmentView", path: "Cadence/Cadence/Features/Plan/RecordAssessmentView.swift"),
        Entry(id: "P080", symbol: "RecordCardioView", path: "Cadence/Cadence/Features/Cardio/RecordCardioView.swift"),
        Entry(id: "P081", symbol: "RecoveryOptionsView", path: "Cadence/Cadence/Features/Home/RecoveryOptionsView.swift"),
        Entry(id: "P082", symbol: "RepSchemePicker", path: "Cadence/Cadence/Features/Home/RepSchemePicker.swift"),
        Entry(id: "P083", symbol: "RepSchemeSheet", path: "Cadence/Cadence/Features/Home/WorkoutPlanExerciseSection.swift"),
        Entry(id: "P084", symbol: "RootTabView", path: "Cadence/Cadence/App/RootTabView.swift"),
        Entry(id: "P085", symbol: "RoutineBuilderStartChoiceView", path: "Cadence/Cadence/Features/Train/QuickLiftRoutineBuilderView.swift"),
        Entry(id: "P086", symbol: "RoutineDetailView", path: "Cadence/Cadence/Features/Library/RoutineDetailView.swift"),
        Entry(id: "P087", symbol: "RoutineExerciseInfoSheet", path: "Cadence/Cadence/Features/Library/RoutineExerciseInfoSheet.swift"),
        Entry(id: "P088", symbol: "RoutineInfoSheet", path: "Cadence/Cadence/Features/Library/RoutineInfoSheet.swift"),
        Entry(id: "P089", symbol: "SessionInlineEditorSheet", path: "Cadence/Cadence/Features/Train/SessionView+RenderingSupport.swift"),
        Entry(id: "P090", symbol: "SessionView", path: "Cadence/Cadence/Features/Train/SessionView.swift"),
        Entry(id: "P091", symbol: "SettingsAdvancedView", path: "Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift"),
        Entry(id: "P092", symbol: "SettingsCoachInsightsView", path: "Cadence/Cadence/Features/Settings/SettingsCoachAndCardioViews.swift"),
        Entry(id: "P093", symbol: "SettingsView", path: "Cadence/Cadence/Features/Settings/SettingsView.swift"),
        Entry(id: "P094", symbol: "StrengthView", path: "Cadence/Cadence/Features/Home/ThisWeekView.swift"),
        Entry(id: "P095", symbol: "SuggestExerciseView", path: "Cadence/Cadence/Features/Home/SuggestExerciseView.swift"),
        Entry(id: "P096", symbol: "SuggestedCardioPreviewView", path: "Cadence/Cadence/Features/Home/WorkoutForYouModalityView.swift"),
        Entry(id: "P097", symbol: "SuggestedExerciseInfoView", path: "Cadence/Cadence/Features/Home/SuggestedExerciseInfoView.swift"),
        Entry(id: "P098", symbol: "SwimRecordView", path: "Cadence/Cadence/Features/Cardio/SwimRecordView.swift"),
        Entry(id: "P099", symbol: "TemplateEditorView", path: "Cadence/Cadence/Features/Train/TemplatesView.swift"),
        Entry(id: "P100", symbol: "TemplatesView", path: "Cadence/Cadence/Features/Train/TemplatesView.swift"),
        Entry(id: "P101", symbol: "TestsView", path: "Cadence/Cadence/Features/Tests/TestsView.swift"),
        Entry(id: "P102", symbol: "TimerCardioSetupView", path: "Cadence/Cadence/Features/Cardio/TimerCardioSetupView.swift"),
        Entry(id: "P103", symbol: "TrainingProgressView", path: "Cadence/Cadence/Features/Progress/ProgressView.swift"),
        Entry(id: "P104", symbol: "TransparencyCenterView", path: "Cadence/Cadence/Features/Settings/TransparencyCenterView.swift"),
        Entry(id: "P105", symbol: "WarmupPhaseCover", path: "Cadence/Cadence/Features/Home/WarmupCover.swift"),
        Entry(id: "P106", symbol: "WeekSurfaceView", path: "Cadence/Cadence/App/WeekSurface.swift"),
        Entry(id: "P107", symbol: "WeeklyGoalsView", path: "Cadence/Cadence/Features/Settings/WeeklyGoalsView.swift"),
        Entry(id: "P108", symbol: "WorkoutOptionsSheet", path: "Cadence/Cadence/Features/Train/WorkoutOptionsSheet.swift"),
        Entry(id: "P109", symbol: "WorkoutPlanEditor", path: "Cadence/Cadence/Features/Home/WorkoutPlanEditor.swift"),
        Entry(id: "P110", symbol: "WorkoutRoutinePicker", path: "Cadence/Cadence/Features/Train/WorkoutRoutinePicker.swift"),
        Entry(id: "P111", symbol: "WorkoutSettingsSheet", path: "Cadence/Cadence/Features/Home/WorkoutSettingsSheet.swift"),
        Entry(id: "P112", symbol: "WorkoutSummaryView", path: "Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift"),
        Entry(id: "P113", symbol: "YogaHomeView", path: "Cadence/Cadence/Features/Yoga/YogaHomeView.swift"),
        Entry(id: "P114", symbol: "YogaPoseInfoView", path: "Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift"),
        Entry(id: "P115", symbol: "YogaPosePickerView", path: "Cadence/Cadence/Features/Yoga/YogaPosePickerView.swift"),
        Entry(id: "P116", symbol: "YogaRoutineBuilderStartChoiceView", path: "Cadence/Cadence/Features/Yoga/CustomYogaRoutineViews.swift"),
        Entry(id: "P117", symbol: "YogaRoutineBuilderView", path: "Cadence/Cadence/Features/Yoga/YogaRoutineBuilderView.swift"),
        Entry(id: "P118", symbol: "YogaRoutineDetailView", path: "Cadence/Cadence/Features/Yoga/YogaRoutineDetailView.swift"),
        Entry(id: "P119", symbol: "YogaRoutineInfoView", path: "Cadence/Cadence/Features/Yoga/YogaInfoSheets.swift"),
        Entry(id: "P120", symbol: "YogaRoutinePlayerView", path: "Cadence/Cadence/Features/Yoga/YogaRoutinePlayerView.swift"),
        Entry(id: "P121", symbol: "YogaSessionSummaryView", path: "Cadence/Cadence/Features/Yoga/YogaSessionSummaryView.swift"),
        Entry(id: "P122", symbol: "StrengthStartView", path: "Cadence/Cadence/Features/Train/StrengthStartView.swift"),
        Entry(id: "P123", symbol: "StrengthSetCardSurface", path: "Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift"),
        Entry(id: "P124", symbol: "StrengthRestSurface", path: "Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift"),
        Entry(id: "P125", symbol: "StrengthOptionsSheet", path: "Cadence/Cadence/Features/Train/StrengthOptionsSheet.swift"),
        Entry(id: "P126", symbol: "StrengthPlanSheet", path: "Cadence/Cadence/Features/Train/StrengthPlanSheets.swift"),
        Entry(id: "P127", symbol: "StrengthSetsSheet", path: "Cadence/Cadence/Features/Train/StrengthSetsSheet.swift"),
        Entry(id: "P128", symbol: "StrengthAddExerciseSheet", path: "Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift"),
        Entry(id: "P129", symbol: "StrengthPlatesSheet", path: "Cadence/Cadence/Features/Train/StrengthPlateHowToSheets.swift"),
        Entry(id: "P130", symbol: "StrengthHowToSheet", path: "Cadence/Cadence/Features/Train/StrengthPlateHowToSheets.swift"),
        Entry(id: "P131", symbol: "StrengthKeypadSheet", path: "Cadence/Cadence/Features/Train/StrengthSheetsBasic.swift"),
        Entry(id: "P132", symbol: "StrengthLastTimeSheet", path: "Cadence/Cadence/Features/Train/StrengthSheetsBasic.swift"),
        Entry(id: "P133", symbol: "StrengthRemoveConfirmationSheet", path: "Cadence/Cadence/Features/Train/StrengthConfirmSheets.swift"),
        Entry(id: "P134", symbol: "StrengthFinishSheet", path: "Cadence/Cadence/Features/Train/StrengthConfirmSheets.swift"),
        Entry(id: "P135", symbol: "ThisWeekDetailView", path: "Cadence/Cadence/Features/Home/ThisWeekDetailView.swift"),
        Entry(id: "P136", symbol: "WhyWorkoutView", path: "Cadence/Cadence/Features/Home/WhyWorkoutView.swift"),
        Entry(id: "P137", symbol: "CardioAllActivitiesView", path: "Cadence/Cadence/Features/Cardio/CardioStartViews.swift"),
        Entry(id: "P138", symbol: "CardioGoalPickerView", path: "Cadence/Cadence/Features/Cardio/CardioStartViews.swift"),
        Entry(id: "P139", symbol: "HRConnectView", path: "Cadence/Cadence/Features/Shared/HRConnectView.swift"),
        Entry(id: "P140", symbol: "YogaStartView", path: "Cadence/Cadence/Features/Yoga/YogaStartView.swift"),
        Entry(id: "P141", symbol: "PlatesAndBarSettingsView", path: "Cadence/Cadence/Features/Settings/PlatesAndBarSettingsView.swift"),
    ]

    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    @Test func everyCatalogScreenHasItsRenderer() throws {
        let root = root()
        #expect(Self.entries.count == 204)
        for entry in Self.entries {
            let url = root.appendingPathComponent(entry.path)
            let source = try String(contentsOf: url, encoding: .utf8)
            let declaration = try Regex(#"\b(struct|enum|class|actor)\s+"# + entry.symbol + #"\b"#)
            #expect(source.firstMatch(of: declaration) != nil,
                    "\(entry.id) \(entry.symbol) missing from \(entry.path)")
        }
    }

    @Test func bothCatalogsCoverAllNineLocales() throws {
        let root = root()
        let paths = [
            "Cadence/Cadence/Localizable.xcstrings",
            "Cadence/Cadence Watch App Watch App/Localizable.xcstrings"
        ]
        let locales = ["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"]
        for path in paths {
            let data = try Data(contentsOf: root.appendingPathComponent(path))
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            let strings = object["strings"] as? [String: Any] ?? [:]
            #expect(!strings.isEmpty, "\(path) has no keys")
            for (key, value) in strings {
                guard let entry = value as? [String: Any] else { continue }
                if (entry["shouldTranslate"] as? Bool) == false { continue }
                if (entry["extractionState"] as? String) == "stale" { continue }
                let localizations = entry["localizations"] as? [String: Any] ?? [:]
                for locale in locales {
                    let unit = localizations[locale]
                    #expect(unit != nil, "\(path): \(key) missing \(locale)")
                }
            }
        }
    }

    @Test func glossaryKeysUseExactTranslationsInBothCatalogs() throws {
        let root = root()
        let expected: [String: [String: String]] = [
            "Today": [
                "en-GB": "Today", "de": "Heute", "es": "Hoy", "fr": "Aujourd’hui",
                "nl": "Vandaag", "pt-BR": "Hoje", "zh-Hans": "今天", "zh-Hant": "今天"
            ],
            "reps": [
                "en-GB": "reps", "de": "Wdh.", "es": "reps.", "fr": "rép.",
                "nl": "herh.", "pt-BR": "rep.", "zh-Hans": "次", "zh-Hant": "次"
            ],
            "Skip": [
                "en-GB": "Skip", "de": "Überspringen", "es": "Omitir", "fr": "Passer",
                "nl": "Overslaan", "pt-BR": "Pular", "zh-Hans": "跳过", "zh-Hant": "略過"
            ],
            "Log set": [
                "en-GB": "Log set", "de": "Satz erfassen", "es": "Registrar serie",
                "fr": "Enregistrer la série", "nl": "Set vastleggen",
                "pt-BR": "Registrar série", "zh-Hans": "记录本组", "zh-Hant": "記錄本組"
            ],
            "Training preferences": [
                "en-GB": "Training preferences", "de": "Trainingsoptionen",
                "es": "Preferencias de entrenamiento", "fr": "Préférences d’entraînement",
                "nl": "Trainingsvoorkeuren", "pt-BR": "Preferências de treino",
                "zh-Hans": "训练偏好", "zh-Hant": "訓練偏好"
            ],
            "Health and Apple Watch": [
                "en-GB": "Health and Apple Watch", "de": "Health und Apple Watch",
                "es": "Salud y Apple Watch", "fr": "Santé et Apple Watch",
                "nl": "Gezondheid en Apple Watch", "pt-BR": "Saúde e Apple Watch",
                "zh-Hans": "健康与 Apple Watch", "zh-Hant": "健康與 Apple Watch"
            ],
            "Data and privacy": [
                "en-GB": "Data and privacy", "de": "Daten und Datenschutz",
                "es": "Datos y privacidad", "fr": "Données et confidentialité",
                "nl": "Gegevens en privacy", "pt-BR": "Dados e privacidade",
                "zh-Hans": "数据与隐私", "zh-Hant": "資料與隱私權"
            ],
            "About and support": [
                "en-GB": "About and support", "de": "Info und Support",
                "es": "Información y soporte", "fr": "Informations et assistance",
                "nl": "Info en ondersteuning", "pt-BR": "Sobre e suporte",
                "zh-Hans": "关于与支持", "zh-Hant": "關於與支援"
            ]
        ]
        for path in ["Cadence/Cadence/Localizable.xcstrings",
                     "Cadence/Cadence Watch App Watch App/Localizable.xcstrings"] {
            let data = try Data(contentsOf: root.appendingPathComponent(path))
            let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
            let strings = object["strings"] as? [String: Any] ?? [:]
            for (key, translations) in expected {
                guard let entry = strings[key] as? [String: Any],
                      let locs = entry["localizations"] as? [String: Any] else {
                    Issue.record("\(path): missing glossary key \(key)")
                    continue
                }
                for (locale, value) in translations {
                    let loc = locs[locale] as? [String: Any] ?? [:]
                    let unit = loc["stringUnit"] as? [String: Any] ?? [:]
                    let actual = unit["value"] as? String ?? ""
                    #expect(actual == value, "\(path): \(key) [\(locale)] = \(actual), expected \(value)")
                }
            }
        }
    }
}
