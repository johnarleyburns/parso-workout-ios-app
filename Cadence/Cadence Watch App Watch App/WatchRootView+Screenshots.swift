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
        WatchScreenshotSupport.seedCatalogFixturesIfRequested(in: context)
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-CadenceWatchScreenshotStrength")
            || WatchScreenshotSupport.wantsRestScreenshot {
            screenshotStrength = true
        } else if arguments.contains("-CadenceWatchScreenshotHowTo") {
            screenshotHowTo = true
        } else if arguments.contains("-CadenceWatchScreenshotIntervals") {
            // Start on a work interval that is still in its normal (red) phase
            // window when the timed capture fires, with a deterministic pulse.
            watchManager.currentBPM = 142
            watchManager.isActive = true
            watchManager.workoutType = "strength"
            watchManager.sessionStart = Date().addingTimeInterval(-120)
            activeIntervalSession = ActiveIntervalSession(
                plan: .tabata(warmup: 0, work: 30, cooldown: 0), kind: "HIIT")
        } else if arguments.contains("-CadenceWatchScreenshotCardio")
                    || arguments.contains("-CadenceWatchScreenshotRoute") {
            activeCardioKind = .run
            activeCardioSpec = WatchScreenshotData.cardioSpec
        }
        #endif
    }


    #if DEBUG
    /// Walk the full interface catalogue in one launch for the simulator
    /// capture script. The raw SwiftUI source name is published to a Documents
    /// state file; each screen announces `READY:<name>` once mounted and waits
    /// for the script's `ACK:<name>` before advancing. No timing guesses.
    @MainActor
    func runScreenshotCatalogIfNeeded() async {
        guard WatchScreenshotSupport.isCatalogAutoLaunch else { return }
        let arguments = ProcessInfo.processInfo.arguments
        let filter: String? = {
            guard let index = arguments.firstIndex(of: "-CadenceWatchScreenshotFilter"),
                  arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }()
        for screen in WatchScreenshotScreen.allCases {
            guard !Task.isCancelled else { return }
            let raw = screen.rawValue
            if let filter, raw.range(of: filter, options: .regularExpression) == nil { continue }
            WatchScreenshotSupport.publishCatalogState("PREPARING:\(raw)")
            WatchScreenshotFixtures.configureManager(screen, manager: watchManager, context: context)
            screenshotCatalogScreen = screen
            if screen == .watchRootView {
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                WatchScreenshotSupport.publishCatalogState("READY:\(raw)")
            }
            let deadline = Date().addingTimeInterval(120)
            var acknowledged = false
            while Date() < deadline {
                guard !Task.isCancelled else { return }
                if WatchScreenshotSupport.readCatalogState() == "ACK:\(raw)" {
                    acknowledged = true
                    break
                }
                try? await Task.sleep(for: .milliseconds(150))
            }
            guard acknowledged else { return }
            try? await Task.sleep(for: .milliseconds(150))
        }
        WatchScreenshotSupport.publishCatalogState("DONE")
    }
    #endif

    /// Rendered as the root view for screenshot launches. A launch-time
    /// NavigationStack push left the hosted Watch simulator on its splash.
    var screenshotStrengthDestination: some View {
        WatchStrengthView(title: "Strength",
                          plannedExerciseNames: ["Bench Press", "Barbell Row"],
                          skipsWarmup: true)
    }

    func discardResumable(_ session: WorkoutSession) {
        guard let payload = WatchResumableSession.discard(session, in: context) else { return }
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }
        WCSession.default.transferUserInfo(payload)
    }
}
