import Foundation
import HealthKit
import OSLog
import CadenceFeatures
import CadenceWorkoutFeatures

private let hrPollingLog = Logger(subsystem: "guru.parso.cadence", category: "WatchHRLiveStatus")

// MARK: - Heart rate to the phone
//
// A phone-started workout streams heart rate to the iPhone over
// WatchConnectivity. It keeps working with the screen off only because the
// app runs as a background workout (`WKBackgroundModes` → `workout-processing`,
// checked by scripts/check-watch-background-modes.sh); while a workout runs in
// the background the session stays reachable and each message wakes the phone.
//
// Cadence (`WatchHRRelaySchedule`): every new reading is sent when it
// arrives, at most once a second; with nothing new, the last value is resent
// every 5 s as a heartbeat. One one-shot timer covers both, so nothing runs
// between readings, which keeps the background workout well clear of the
// CPU use watchOS suspends apps for.

extension WatchWorkoutManager {
    private var uptimeNow: TimeInterval { ProcessInfo.processInfo.systemUptime }

    /// WatchConnectivity calls error handlers on its own background queue. A
    /// closure formed inside a `@MainActor` method inherits that isolation and
    /// traps there (Swift 6), which closed the Watch app the moment a live
    /// heart-rate send failed while the phone was connecting. These handlers
    /// must come from nonisolated factories; see
    /// scripts/check-watch-handler-isolation.sh.
    nonisolated static func liveSendErrorHandler(_ what: String) -> @Sendable (any Error) -> Void {
        { error in
            hrPollingLog.debug("live HR \(what, privacy: .public) send failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// HealthKit also answers off the main actor.
    nonisolated static func mirrorSendHandler(owner: WatchWorkoutManager) -> @Sendable (Bool, (any Error)?) -> Void {
        { [weak owner] sent, _ in
            guard !sent else { return }
            Task { @MainActor [weak owner] in owner?.restartMirroringIfDue() }
        }
    }

    /// The mirrored link to the phone does not come back by itself after a
    /// drop. It is the route that keeps working with the screen dimmed, so ask
    /// for it again, at most every few seconds.
    func restartMirroringIfDue() {
        guard phoneRequestID != nil, let session, session.state == .running || session.state == .paused,
              uptimeNow - lastMirrorRestartUptime >= Self.mirrorRestartGap else { return }
        lastMirrorRestartUptime = uptimeNow
        session.startMirroringToCompanionDevice(completion: Self.mirrorRestartHandler())
    }

    private static let mirrorRestartGap: TimeInterval = 8

    nonisolated private static func mirrorRestartHandler() -> @Sendable (Bool, (any Error)?) -> Void {
        { started, _ in hrPollingLog.info("mirroring restarted: \(started)") }
    }

    /// A heart-rate reading from HealthKit (`sampleEnd` is the end of its
    /// sample) or from a Bluetooth strap (`nil`). Sends it to the phone unless
    /// it was already handled.
    func relayReading(_ bpm: Double, endingAt sampleEnd: Date?) {
        // Never drop a real reading just because the phone's command has not
        // been adopted: hold it (bounded) until a matching adoption claims it.
        if phoneRequestID == nil {
            if phoneLaunchPendingSince != nil {
                unclaimedHR.append(bpm: bpm, sampleEnd: sampleEnd ?? Date(), isHealthKit: sampleEnd != nil)
            }
            return
        }
        guard relaySchedule.observeReading(endingAt: sampleEnd, uptime: uptimeNow) else { return }
        // A strap reading has no sample time; stamp it when observed.
        lastObservedReading = (bpm, sampleEnd ?? Date(), sampleEnd != nil)
        sendHeartRateToPhoneSoon()
    }

    /// Live-display copy over the mirrored workout session. The durable outbox
    /// and WatchConnectivity paths are unchanged and remain authoritative.
    /// Heartbeats go this way too: with the screen dimmed it can be the only route.
    func sendHeartRateToMirroredPhone(bpm: Double, sampleEnd: Date) {
        guard let session,
              let phoneWorkoutSessionID,
              let captureEpoch = phoneCaptureEpoch,
              let request = phoneRequestID.flatMap(UUID.init(uuidString:)) else { return }
        let packet = WatchHRMirrorPacket(
            phoneWorkoutSessionID: phoneWorkoutSessionID,
            watchRequestID: request,
            captureEpoch: captureEpoch,
            sampleEnd: sampleEnd.timeIntervalSince1970,
            bpm: bpm
        )
        guard let data = try? JSONEncoder().encode(packet) else { return }
        session.sendToRemoteWorkoutSession(data: data, completion: Self.mirrorSendHandler(owner: self))
    }

    /// Sends the latest value now, or as soon as the minimum gap allows.
    /// Also used when the phone becomes reachable again after a blip.
    func sendHeartRateToPhoneSoon() {
        guard phoneRequestID != nil else { return }
        let wait = relaySchedule.delayBeforeSending(uptime: uptimeNow)
        if wait > 0 {
            scheduleHeartRateRelay(after: wait)
        } else {
            sendHeartRateToPhone()
        }
    }

    /// Sends `currentBPM`, then arms the heartbeat. The mirrored copy goes even
    /// when the phone is not reachable for messages. With no new reading for
    /// longer than `sensorQuietLimit` the last value is not resent, so a lost
    /// sensor shows as stale on the phone instead of a frozen live value.
    private func sendHeartRateToPhone() {
        defer { scheduleHeartRateRelay(after: WatchHRRelaySchedule.heartbeatInterval) }
        guard let requestID = phoneRequestID,
              let liveRequestID = UUID(uuidString: requestID) else { return }
        let session = wcSession.flatMap { $0.isReachable ? $0 : nil }
        if relaySchedule.isNewestReadingStale(uptime: uptimeNow) {
            // Liveness only: proves the route works without resending a stale BPM.
            let status = WatchHRLiveStatus(requestID: liveRequestID,
                                           lastRealSampleEnd: lastObservedReading?.end,
                                           sensorHasFreshReading: false)
            session?.sendMessage(status.payload, replyHandler: nil,
                                errorHandler: Self.liveSendErrorHandler("status"))
            return
        }
        guard let bpm = lastObservedReading?.bpm ?? currentBPM, bpm > 0 else { return }
        var payload: [String: Any] = ["bpm": bpm, "active": true, "requestID": requestID, "v": 1]
        // Only a real measurement carries its own end time; a heartbeat resend
        // reuses it, so the phone deduplicates instead of inventing coverage.
        if let observed = lastObservedReading {
            payload["bpm"] = observed.bpm
            payload["sampleEnd"] = observed.end.timeIntervalSince1970
            payload["source"] = observed.isHealthKit ? "watchHealthKit" : "watchBLE"
            sendHeartRateToMirroredPhone(bpm: observed.bpm, sampleEnd: observed.end)
        }
        session?.sendMessage(payload, replyHandler: nil,
                            errorHandler: Self.liveSendErrorHandler("sample"))
        relaySchedule.recordSend(uptime: uptimeNow)
    }

    /// Replaces the pending relay timer. One timer at a time: either a reading
    /// waiting out the minimum gap, or the next heartbeat.
    private func scheduleHeartRateRelay(after delay: TimeInterval) {
        relayTimer?.invalidate()
        relayTimer = nil
        guard isActive || isMonitoring, phoneRequestID != nil else { return }
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in self?.heartRateRelayTimerFired() }
        }
        // Lets watchOS batch this wake-up with others.
        timer.tolerance = delay >= WatchHRRelaySchedule.heartbeatInterval ? 0.5 : 0.1
        relayTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func heartRateRelayTimerFired() {
        relayTimer = nil
        guard isActive || isMonitoring else { return }
        // Picks up a reading whose builder callback has not arrived yet, so the
        // phone never waits on a delayed callback for longer than a heartbeat.
        refreshHeartRateFromBuilder()
        flushHeartRateOutboxIfDue()
        sendHeartRateToPhone()
    }

    func stopHeartRateRelay() {
        relayTimer?.invalidate()
        relayTimer = nil
        relaySchedule.reset()
        lastObservedReading = nil
    }

    /// Persists a physiological reading exactly once (see `WatchHeartRateSampleRecorder`).
    /// Relay heartbeats/retries never call this.
    func recordHeartRateSample(_ bpm: Double, sampleEnd: Date?, replacingDuplicate: Bool = false) {
        journalHeartRate(bpm, sampleEnd: sampleEnd)
        guard let start = cardioSessionStart ?? sessionStart else { return }
        hrRecorder.record(bpm: bpm, sampleEnd: sampleEnd, now: Date(), sessionStart: start,
                          replacingDuplicate: replacingDuplicate)
    }

    // MARK: - Watch display refresh

    /// Refreshes the Watch's own heart-rate display every second while the
    /// app is active. It pauses when the app resigns active (wrist down, screen
    /// off or dimmed, another app); a dimmed Always-On screen still updates
    /// from each new reading, which arrives about as often as the poll would
    /// find one. The relay above does not depend on it.
    func startHeartRatePolling() {
        hrPollTimer?.invalidate()
        hrPollTimer = nil
        guard displayActive else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.pollHeartRate() }
        }
        timer.tolerance = 0.2
        hrPollTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    /// Called by the app delegate as the app becomes active (screen on, app in
    /// front) or resigns active (wrist down, screen off, another app).
    func setDisplayActive(_ active: Bool) {
        displayActive = active
        if active {
            reconcileWatchStrengthInactivity() // screen wake reconciles; it never extends the deadline
            enablePendingSwimWaterLock()
            if isActive || isMonitoring { startHeartRatePolling() }
        } else {
            hrPollTimer?.invalidate()
            hrPollTimer = nil
        }
    }

    #if DEBUG
    var isHeartRatePollingForTesting: Bool { hrPollTimer?.isValid == true }
    var isHeartRateRelayArmedForTesting: Bool { relayTimer?.isValid == true }
    #endif

    fileprivate func pollHeartRate() {
        refreshHeartRateAge()
        guard isActive || isMonitoring, let reading = latestBuilderHeartRate() else { return }
        applyPolledHeartRate(reading.bpm, sampleEnd: reading.sampleEnd)
    }

    /// Updates the displayed value from the builder without relaying it; the
    /// caller sends.
    private func refreshHeartRateFromBuilder() {
        guard usesWristHeartRate, let reading = latestBuilderHeartRate() else { return }
        noteHeartRate(reading.bpm, sampleEnd: reading.sampleEnd)
        // Runs with the screen off too, so sparse builder callbacks never lose a sample.
        recordHeartRateSample(reading.bpm, sampleEnd: reading.sampleEnd)
        guard relaySchedule.observeReading(endingAt: reading.sampleEnd, uptime: uptimeNow) else { return }
        if let end = reading.sampleEnd { lastObservedReading = (reading.bpm, end, true) }
    }

    private func latestBuilderHeartRate() -> (bpm: Double, sampleEnd: Date?)? {
        guard let builder,
              let statistics = builder.statistics(for: HKQuantityType(.heartRate)),
              let quantity = statistics.mostRecentQuantity() else { return nil }
        return (quantity.doubleValue(for: HKUnit(from: "count/min")),
                statistics.mostRecentQuantityDateInterval()?.end)
    }
}
