#if DEBUG
import Foundation

/// Debug-only catalogue of every user-facing Apple Watch screen. The raw value
/// is the SwiftUI source type name so simulator filenames, the website
/// captions, and the code can be reconciled exactly.
enum WatchScreenshotScreen: String, CaseIterable, Hashable {
    // Home & navigation
    case watchRootView = "WatchRootView"
    case watchWeekView = "WatchWeekView"
    case watchMuscleCoverageView = "WatchMuscleCoverageView"
    case watchMyWorkoutsView = "WatchMyWorkoutsView"
    case watchSettingsView = "WatchSettingsView"
    case hrSettingsView = "HRSettingsView"
    case liveHRView = "LiveHRView"
    case watchUnitsView = "WatchUnitsView"
    case watchAboutView = "WatchAboutView"
    case watchAllCardioPicker = "WatchAllCardioPicker"
    case watchCardioPickerView = "WatchCardioPickerView"
    case watchHealthAuthorizationView = "WatchHealthAuthorizationView"
    case watchPhoneWorkoutView = "WatchPhoneWorkoutView"
    case watchStoreRecoveryView = "WatchStoreRecoveryView"
    case watchQuickCardioStartView = "WatchQuickCardioStartView"

    // Yoga
    case watchYogaHomeView = "WatchYogaHomeView"
    case watchYogaRoutineDetailView = "WatchYogaRoutineDetailView"
    case watchYogaRoutinePlayerView = "WatchYogaRoutinePlayerView"
    case watchYogaSummaryView = "WatchYogaSummaryView"

    // Strength, Lift setup, and history
    case watchHomeSuggestedStrengthView = "WatchHomeSuggestedStrengthView"
    case watchStrengthPreview = "WatchStrengthPreview"
    case watchPreviewRepPicker = "WatchPreviewRepPicker"
    case watchPreviewPartnerPicker = "WatchPreviewPartnerPicker"
    case watchPreviewRestPicker = "WatchPreviewRestPicker"
    case watchPreviewAddExerciseView = "WatchPreviewAddExerciseView"
    case watchLiftWhyView = "WatchLiftWhyView"
    case watchPreviousListView = "WatchPreviousListView"
    case watchPreviousDetailView = "WatchPreviousDetailView"
    case watchStrengthView = "WatchStrengthView"
    case watchStrengthControlsPage = "WatchStrengthControlsPage"
    case watchSetKeypadView = "WatchSetKeypadView"
    case watchRestView = "WatchRestView"
    case watchStrengthHomeView = "WatchStrengthHomeView"
    case watchHeartPage = "WatchHeartPage"
    case watchPartnersView = "WatchPartnersView"
    case watchWarmUpView = "WatchWarmUpView"
    case watchCoolDownView = "WatchCoolDownView"
    case watchStrengthSummaryView = "WatchStrengthSummaryView"
    case watchStrengthReviewView = "WatchStrengthReviewView"
    case watchAddExerciseView = "WatchAddExerciseView"
    case watchAddExercisePicker = "WatchAddExercisePicker"
    case watchCustomExerciseForm = "WatchCustomExerciseForm"
    case watchAddExercisePreview = "WatchAddExercisePreview"
    case watchSuggestedExerciseView = "WatchSuggestedExerciseView"
    case watchSuggestedExerciseInfoView = "WatchSuggestedExerciseInfoView"
    case watchRPEPickerSheet = "WatchRPEPickerSheet"
    case watchCitationCard = "WatchCitationCard"
    case watchPhaseTimerView = "WatchPhaseTimerView"
    case watchMyWorkoutDestination = "WatchMyWorkoutDestination"
    case watchPlannedWorkoutDetailView = "WatchPlannedWorkoutDetailView"
    case watchHistoricalWorkoutSummaryView = "WatchHistoricalWorkoutSummaryView"
    case watchBasicWorkoutFallbackView = "WatchBasicWorkoutFallbackView"

    // Cardio & intervals
    case watchCardioSetupView = "WatchCardioSetupView"
    case watchSwimHelpView = "WatchSwimHelpView"
    case watchIntervalPickerView = "WatchIntervalPickerView"
    case watchIntervalInfoView = "WatchIntervalInfoView"
    case watchIntervalSetupView = "WatchIntervalSetupView"
    case watchCardioSuggestReviewView = "WatchCardioSuggestReviewView"
    case watchCardioSessionView = "WatchCardioSessionView"
    case watchCardioView = "WatchCardioView"
    case watchCardioControlsView = "WatchCardioControlsView"
    case watchCardioSummaryView = "WatchCardioSummaryView"
    case watchIntervalView = "WatchIntervalView"
}
#endif
