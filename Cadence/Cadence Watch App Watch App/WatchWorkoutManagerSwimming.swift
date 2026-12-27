import Foundation
import HealthKit
import WatchKit
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchWorkoutManager {
    static func swimSpec(from config: HKWorkoutConfiguration) -> WorkoutConfigurationSpec? {
        guard config.activityType == .swimming else { return nil }
        let location: WorkoutConfigurationSpec.Location = config.swimmingLocationType == .openWater
            ? .openWater : .pool(lapLength: config.lapLength?.doubleValue(for: .meter()) ?? 25)
        return WorkoutConfigurationSpec(kind: .swim, location: location)
    }

    /// Retry on foreground activation if the running callback arrived in the
    /// background. Do not re-lock every wrist raise after the user unlocks.
    func enablePendingSwimWaterLock() {
        let device = WKInterfaceDevice.current()
        guard !simulatesHealthKit, WatchSwimSetup.shouldWaterLock(
            pending: swimWaterLockPending, running: session?.state == .running,
            foreground: WKApplication.shared().applicationState == .active,
            supported: device.waterResistanceRating == .wr50) else { return }
        swimWaterLockPending = false
        if !device.isWaterLockEnabled { device.enableWaterLock() }
    }

    @discardableResult
    func enableWaterLock() -> Bool {
        let device = WKInterfaceDevice.current()
        guard !simulatesHealthKit, session?.state == .running || session?.state == .paused,
              WKApplication.shared().applicationState == .active,
              device.waterResistanceRating == .wr50 else { return false }
        swimWaterLockPending = false
        device.enableWaterLock()
        return true
    }

    func applyLapEvent(builderID: ObjectIdentifier) {
        guard builder.map(ObjectIdentifier.init) == builderID, !isSwimSession else { return }
        autoLapCount += 1
    }

    func handleSessionStateChange(_ state: HKWorkoutSessionState, from: HKWorkoutSessionState? = nil, date: Date = Date()) {
        if workoutType == "strength" {
            let kind: StrengthPauseProvenance.HKStateKind
            switch state {
            case .running: kind = .running
            case .paused: kind = .paused
            case .ended, .stopped: kind = .terminal
            default: kind = .other
            }
            switch strengthPause.healthKitTransition(to: kind, now: date) {
            case .pause: elapsedTracker.startPause(now: date)
            case .resume: elapsedTracker.resume(now: date)
            case .none: break
            }
        }
        if state == .running || state == .paused,
           let wish = pauseIntent.confirmed(paused: state == .paused), cardioOwnsSession {
            // Pressed again before Health had caught up with the first press.
            if wish { session?.pause() } else { session?.resume() }
        }
        reconcileWatchStrengthInactivity() // reconcile only; never counts as activity
        reconcileCardioInactivity()
        if state == .paused { route.pause(at: date) } else if state == .running { route.resume(at: date) }
        if state == .running {
            startHeartRatePolling()
            sendHeartRateToPhoneSoon()
            enablePendingSwimWaterLock()
        } else if (state == .ended || state == .stopped), isActive || isMonitoring {
            stopWorkout(save: false)
        }
    }
}
