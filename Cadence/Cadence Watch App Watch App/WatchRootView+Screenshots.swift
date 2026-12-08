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
        if arguments.contains("-CadenceWatchScreenshotStrength")
            || WatchScreenshotSupport.wantsRestScreenshot {
            screenshotStrength = true
        } else if arguments.contains("-CadenceWatchScreenshotHowTo") {
            screenshotHowTo = true
        } else if arguments.contains("-CadenceWatchScreenshotIntervals") {
            // Start on the work interval so the capture shows the live HIIT UI,
            // not the warm-up or a pre-roll frame.
            activeIntervalSession = ActiveIntervalSession(
                plan: .tabata(warmup: 0, cooldown: 0), kind: "HIIT")
        } else if arguments.contains("-CadenceWatchScreenshotCardio") {
            activeCardioKind = .other
            activeCardioSpec = WorkoutConfigurationSpec(for: "other")
        }
        #endif
    }

    /// Rendered as the root view for screenshot launches. A launch-time
    /// NavigationStack push left the hosted Watch simulator on its splash.
    var screenshotStrengthDestination: some View {
        WatchStrengthView(title: "Quick Lift",
                          plannedExerciseNames: ["Bench Press", "Barbell Row"],
                          skipsWarmup: true)
    }

    func discardResumable(_ session: WorkoutSession) {
        guard let payload = WatchResumableSession.discard(session, in: context) else { return }
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(payload)
    }
}
