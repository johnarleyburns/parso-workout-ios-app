import SwiftUI
import SwiftData
import WatchConnectivity
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchRootView {
    /// Debug-only App Screenshots launch routing. Production returns immediately.
    @MainActor
    func applyScreenshotRoute(in context: ModelContext) {
        #if DEBUG
        guard WatchScreenshotSupport.isScreenshotLaunch else { return }
        WatchScreenshotSupport.seedIfRequested(in: context)
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-CadenceWatchScreenshotStrength") {
            screenshotStrength = true
        } else if arguments.contains("-CadenceWatchScreenshotCardio") {
            activeCardioKind = .other
            activeCardioSpec = WorkoutConfigurationSpec(for: "other")
        }
        #endif
    }

    var screenshotStrengthDestination: some View {
        WatchStrengthView(title: "Quick Lift",
                          plannedExerciseNames: ["Bench Press", "Barbell Row"])
    }

    func discardResumable(_ session: WorkoutSession) {
        guard let payload = WatchResumableSession.discard(session, in: context) else { return }
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(payload)
    }
}
