import Foundation
import HealthKit
import WatchKit
import WidgetKit
import CadenceFeatures
import CadenceWorkoutFeatures

// MARK: - Workouts the iPhone opens on the Watch
//
// When Cladiron isn't running on the Watch, the phone opens it with
// `HKHealthStore.startWatchApp(with:)`. watchOS launches or wakes the app and
// hands the workout configuration to `CadenceWatchAppDelegate.handle(_:)`,
// possibly with the screen off. The workout starts at once, because a running
// workout is what keeps the app alive in the background. Before launching, the
// phone queues its `start_workout` command with `transferUserInfo`; that is
// delivered, in order, once WatchConnectivity activates here and attaches the
// phone's request ID to this workout (`adoptPhoneLaunchedWorkout`).

extension WatchWorkoutManager {
    /// How long a phone-launched workout waits for the phone's command before
    /// ending itself, so a launch the phone never follows up (the phone app
    /// quit, or the attempt was cancelled) doesn't leave a workout running.
    /// Long enough for the durable (`transferUserInfo`) copy of the command and
    /// the phone's reconciliation to arrive; a valid workout is not ended
    /// merely because the interactive packet was missed.
    static let phoneLaunchAdoptionTimeout: Duration = .seconds(600)

    func startPhoneLaunchedWorkout(configuration: HKWorkoutConfiguration) {
        setDisplayActive(WKApplication.shared().applicationState == .active)
        activateWCSessionForBackgroundLaunch()
        // Already running: the phone's command arrived first (it owns the
        // workout), or the user is in a Watch workout, which the command will
        // be told about.
        guard !isActive, !isMonitoring else { return }
        guard startWorkout(type: Self.rawType(for: configuration.activityType), spec: Self.swimSpec(from: configuration)) else { return }
        let launchedAt = Date()
        phoneLaunchPendingSince = launchedAt
        unclaimedHR.discard()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.phoneLaunchAdoptionTimeout)
            self?.endUnclaimedPhoneLaunch(startedAt: launchedAt)
        }
    }

    /// Attaches the phone's request to the workout its launch started, or
    /// renames a phone-owned workout of the same type when the phone asks
    /// again. Returns false when there is no such workout to adopt.
    func adoptPhoneLaunchedWorkout(requestID: UUID, type: String, phoneWorkoutSessionID: UUID? = nil,
                                  captureEpoch: UUID? = nil) -> Bool {
        // The phone repeated a request this workout already belongs to.
        if isActive, phoneRequestID == requestID.uuidString, workoutType == type {
            sendHeartRateToPhoneSoon()
            return true
        }
        let state = WatchPhoneAdoptionPolicy.State(
            isActive: isActive, awaitingPhoneCommand: phoneLaunchPendingSince != nil,
            currentRequestID: phoneRequestID, currentType: workoutType,
            hasWatchOwnedCardio: cardioSessionStart != nil)
        guard WatchPhoneAdoptionPolicy.canAdopt(state, requestedType: type) else { return false }
        // Readings already journaled belong to the previous request.
        if phoneRequestID != nil { endPhoneWorkoutJournal() }
        phoneLaunchPendingSince = nil
        phoneRequestID = requestID.uuidString
        bindPhoneWorkoutSession(phoneWorkoutSessionID, captureEpoch: captureEpoch)
        workoutType = type
        persistWorkoutMetadata(type: type, monitoring: false)
        publishComplicationState()
        // Readings measured before adoption belong to this launch's session
        // window; relay the newest, then the heartbeat resumes normally.
        if let launchStart = sessionStart,
           let newest = unclaimedHR.claim(from: launchStart, through: Date()).last,
           relaySchedule.observeReading(endingAt: newest.isHealthKit ? newest.sampleEnd : nil, uptime: ProcessInfo.processInfo.systemUptime) {
            lastObservedReading = (newest.bpm, newest.sampleEnd, newest.isHealthKit)
            currentBPM = newest.bpm
        }
        // Sends a reading that is already in, and arms the heartbeat, which
        // reads the builder even while the screen is off.
        sendHeartRateToPhoneSoon()
        return true
    }

    /// watchOS relaunched the app in the background to recover a workout that
    /// was running when it quit or crashed. Reattach before any UI exists so
    /// a phone-started workout keeps streaming.
    func recoverAfterBackgroundRelaunch() {
        setDisplayActive(WKApplication.shared().applicationState == .active)
        activateWCSessionForBackgroundLaunch()
        recoverActiveWorkoutIfNeeded()
    }

    /// A launch can skip the UI (screen off), and with it the root view's own
    /// activation; queued commands and the relay need the session.
    private func activateWCSessionForBackgroundLaunch() {
        guard !simulatesHealthKit, wcSession?.activationState != .activated else { return }
        activateWCSession()
    }

    private func endUnclaimedPhoneLaunch(startedAt: Date) {
        guard phoneLaunchPendingSince == startedAt, phoneRequestID == nil, isActive else { return }
        unclaimedHR.discard()
        stopWorkout(save: false)
    }

    /// Read-only answer to the phone's `query_state`: what this Watch actually
    /// owns, without BPM values or HealthKit identifiers.
    func stateReport(queryIssuedAt: TimeInterval?) -> WatchHRStateReport {
        // The phone is asking because it shows nothing: send the reading too.
        sendHeartRateToPhoneSoon()
        return WatchHRStateReport(
            isWorkoutActive: isActive || isMonitoring,
            healthKitRunning: session?.state == .running,
            workoutType: workoutType,
            adoptedRequestID: phoneRequestID.flatMap(UUID.init(uuidString:)),
            adoptedPhoneSessionID: phoneWorkoutSessionID,
            awaitingAdoption: phoneLaunchPendingSince != nil && phoneRequestID == nil,
            lastRealSampleAt: lastObservedReading?.isHealthKit == true ? lastObservedReading?.end : nil,
            queryIssuedAt: queryIssuedAt)
    }
}

extension WatchWorkoutManager {
    /// Mirrors "a workout is running" to the complication's App Group store, then reloads it. Written
    /// synchronously on the same transitions that flip `isActive`, so the widget never lags the app.
    func publishComplicationState() {
        let marker = (isActive && !isMonitoring)
            ? CadenceWatchActiveWorkout(workoutType: workoutType ?? "workout", startedAt: sessionStart ?? Date())
            : nil
        CadenceWatchComplicationState.setActive(marker)
        WidgetCenter.shared.reloadTimelines(ofKind: "CadenceWatchSmartStackWidget")
    }
}
