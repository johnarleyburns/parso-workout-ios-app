#if DEBUG
import Foundation
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures

extension WatchScreenshotFixtures {
    /// Resets the shared manager to a clean, deterministic baseline before each
    /// catalogue screen, then sets only the live state that screen reads. No
    /// HealthKit workout is started during the catalogue walk.
    @MainActor
    static func configureManager(_ screen: WatchScreenshotScreen,
                                 manager: WatchWorkoutManager,
                                 context: ModelContext) {
        if manager.isActive || manager.isMonitoring || manager.phoneRequestID != nil
            || manager.session != nil {
            manager.stopWorkout(save: false)
        }
        manager.isActive = false
        manager.isMonitoring = false
        manager.workoutType = nil
        manager.phoneRequestID = nil
        manager.phoneLaunchPendingSince = nil
        manager.workoutStartError = nil
        manager.sessionStart = nil
        manager.cardioSessionStart = nil
        manager.savedSummary = nil
        manager.currentBPM = 128
        manager.cardioAutoPaused = false
        manager.lastPhoneSyncError = nil
        manager.phoneSyncState = .synced(Date().addingTimeInterval(-1800))
        manager.lastPhoneSyncAt = Date().addingTimeInterval(-1800)
        manager.hrSource = .appleWatch
        manager.bleState = nil
        manager.bleBattery = nil
        manager.recentPartnerNames = ["Alex", "Sam"]
        manager.todayPlan = WatchScreenshotData.todayPlan
        manager.weekSummary = WatchScreenshotData.weekSummary
        manager.pendingCardioCompletions = []
        manager.weekLocalOverlays = []
        manager.strengthInactivityNotice = nil
        manager.cardioInactivityNotice = nil
        manager.abandonedSessionNotice = nil
        manager.elapsedTracker.reset()
        manager.resetFinalizedStrengthCapture()

        switch screen {
        case .liveHRView:
            manager.isMonitoring = true
            manager.workoutType = "monitoring"
            manager.currentBPM = 142
            manager.sessionStart = Date().addingTimeInterval(-90)
        case .watchPhoneWorkoutView:
            manager.isActive = true
            manager.phoneRequestID = UUID().uuidString
            manager.workoutType = "strength"
            manager.currentBPM = 142
            manager.sessionStart = Date().addingTimeInterval(-60)
        case .watchStrengthControlsPage, .watchSetKeypadView, .watchRestView,
             .watchStrengthHomeView, .watchPartnersView, .watchWarmUpView,
             .watchCoolDownView, .watchStrengthSummaryView, .watchStrengthReviewView,
             .watchStrengthView, .watchAddExerciseView:
            manager.isActive = true
            manager.workoutType = "strength"
            manager.sessionStart = Date().addingTimeInterval(-754)
            manager.currentBPM = 132
        case .watchHeartPage:
            manager.isActive = true
            manager.workoutType = "strength"
            manager.sessionStart = Date().addingTimeInterval(-754)
            manager.currentBPM = 142
        case .watchYogaRoutinePlayerView:
            manager.isActive = true
            manager.workoutType = "strength"
            manager.sessionStart = Date().addingTimeInterval(-300)
            manager.currentBPM = 118
        case .watchIntervalView, .watchIntervalRecoverView,
             .watchBoxingWorkView, .watchBoxingRestView, .watchBoxingNextRoundView:
            manager.isActive = true
            manager.workoutType = "strength"
            manager.sessionStart = Date().addingTimeInterval(-120)
            manager.currentBPM = 142
        case .watchCardioSessionView:
            manager.currentBPM = 142
        case .watchCardioView:
            manager.currentBPM = 142
        case .watchWorkoutViewsView:
            WatchWorkoutViewPreferences.setFirstFace(.performance, for: .run)
        case .watchHealthAuthorizationView:
            manager.hrAuthorized = false
            manager.workoutShareAuthorized = false
        default:
            break
        }
    }
}
#endif
