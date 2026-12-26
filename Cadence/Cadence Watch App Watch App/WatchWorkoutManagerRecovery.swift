import Foundation
import HealthKit
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchWorkoutManager {
    enum BLEConnectionState { case scanning, connected, disconnected }

    static func activityType(for rawType: String) -> HKWorkoutActivityType {
        switch rawType {
        case "boxing": return .boxing
        case "hiit": return .highIntensityIntervalTraining
        case "run": return .running
        case "cycle": return .cycling
        case "swim": return .swimming
        case "walk": return .walking
        case "rowing": return .rowing
        case "elliptical": return .elliptical
        case "stairClimber", "stairclimber", "stair_climber", "stairs": return .stairClimbing
        case "dance": return .cardioDance
        case "yoga": return .yoga
        case "meditation": return .mindAndBody
        case "other": return .other
        default: return .functionalStrengthTraining
        }
    }
}

extension WatchWorkoutManager {
    /// Reattaches to a HealthKit workout that survived a Watch app crash or
    /// process relaunch. HealthKit owns the workout session, so reopening the
    /// app must recover that session instead of starting a second one.
    ///
    /// Both the app delegate (background relaunch) and the root view can ask;
    /// `recoveryInFlight` makes the second request a no-op until the first
    /// answers.
    func recoverActiveWorkoutIfNeeded() {
        guard !simulatesHealthKit, !isActive, !isMonitoring, !recoveryInFlight else { return }
        // Always ask HealthKit, even without our saved metadata: a session whose metadata was
        // cleared while it kept running is exactly the one that recorded for 27 hours.
        recoveryInFlight = true
        store.recoverActiveWorkoutSession { [weak self] recovered, _ in
            guard let recovered else {
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.recoveryInFlight = false
                    // A workout started meanwhile owns the saved metadata.
                    guard !self.isActive, !self.isMonitoring else { return }
                    self.clearPersistedWorkoutMetadata()
                    self.settleOrphanCardioRecord()
                }
                return
            }
            Task { @MainActor [weak self] in
                self?.recoveryInFlight = false
                self?.attachRecoveredWorkout(recovered)
            }
        }
    }

    func beginSession(activity: HKWorkoutActivityType, spec: WorkoutConfigurationSpec? = nil) {
        let config = HKWorkoutConfiguration()
        config.activityType = activity; config.locationType = .indoor
        isSwimSession = activity == .swimming
        isOutdoorSession = false
        activeSwimSpec = isSwimSession ? spec ?? WorkoutConfigurationSpec(for: "swim") : nil
        swimProgress = WatchSwimProgress(poolLengthMeters: activeSwimSpec?.poolLengthMeters)
        swimWaterLockPending = isSwimSession
        if let spec {
            switch spec.location {
            case .indoor: break
            case .outdoor: config.locationType = .outdoor; isOutdoorSession = true
            case .pool(let lapLength):
                config.swimmingLocationType = .pool; isSwimSession = true
                if #available(watchOS 10.0, *) { config.lapLength = HKQuantity(unit: .meter(), doubleValue: lapLength) }
            case .openWater:
                config.swimmingLocationType = .openWater; config.locationType = .outdoor
                isSwimSession = true; isOutdoorSession = true
            }
        }
        sessionStart = Date(); manualLapCount = 0; autoLapCount = 0
        guard !simulatesHealthKit else { return }
        do {
            let s = try HKWorkoutSession(healthStore: store, configuration: config)
            session = s
            let b = s.associatedWorkoutBuilder()
            b.dataSource = HKLiveWorkoutDataSource(healthStore: store, workoutConfiguration: config)
            b.delegate = self; builder = b; s.delegate = self
            let id = ObjectIdentifier(b)
            let gate = MirrorStartGate()
            let startPrimary: @MainActor () -> Void = { [weak self, weak s, weak b] in
                guard gate.claim() else { return }
                guard let self, let s, let b,
                      self.session === s, self.builder === b else { return }
                let startedAt = Date()
                s.startActivity(with: startedAt)
                b.beginCollection(withStart: startedAt) { @Sendable [weak self] success, error in
                    guard !success else { return }
                    let message = error?.localizedDescription ?? "Workout measurements could not start."
                    Task { @MainActor [weak self] in
                        guard let self, self.builder.map(ObjectIdentifier.init) == id else { return }
                        self.workoutStartError = message
                        self.stopWorkout(save: false)
                    }
                }
            }
            // Mirror setup is best-effort: failure never blocks the workout.
            s.startMirroringToCompanionDevice { @Sendable _, mirrorError in
                if let mirrorError {
                    NSLog("Workout mirroring failed (nonfatal): %@", mirrorError.localizedDescription)
                }
                Task { @MainActor in startPrimary() }
            }
            if hrSource == .bluetooth { startBLE() }
        } catch {
            workoutStartError = error.localizedDescription
            isActive = false
            isMonitoring = false
            session = nil
            builder = nil
            sessionStart = nil
            clearPersistedWorkoutMetadata()
        }
    }

    private func attachRecoveredWorkout(_ recovered: HKWorkoutSession) {
        guard !isActive, !isMonitoring else { return }
        let defaults = UserDefaults.standard
        let plan = WatchRecoveredSessionPlan(
            state: Self.planState(recovered.state),
            persistedMonitoring: defaults.bool(forKey: PersistedWorkoutKey.monitoring),
            persistedPhoneRequestID: defaults.string(forKey: PersistedWorkoutKey.phoneRequestID))
        switch plan.action {
        case .discardEnded:
            clearPersistedWorkoutMetadata()
            return
        case .endStopped:
            // Stopped but never ended: finish ending it rather than leave it pending.
            recovered.end()
            clearPersistedWorkoutMetadata()
            return
        case .adopt: break
        }

        let recoveredType = defaults.string(forKey: PersistedWorkoutKey.type)
            ?? Self.rawType(for: recovered.workoutConfiguration.activityType)

        session = recovered
        recovered.delegate = self
        let recoveredBuilder = recovered.associatedWorkoutBuilder()
        recoveredBuilder.dataSource = HKLiveWorkoutDataSource(
            healthStore: store,
            workoutConfiguration: recovered.workoutConfiguration)
        recoveredBuilder.delegate = self
        builder = recoveredBuilder

        workoutType = recoveredType
        phoneRequestID = plan.phoneRequestID
        restorePhoneWorkoutSession()
        isMonitoring = plan.isMonitoring
        isActive = plan.isActive
        heartRateEnabled = true
        gpsEnabled = recovered.workoutConfiguration.locationType == .outdoor
        isOutdoorSession = gpsEnabled
        isSwimSession = recovered.workoutConfiguration.activityType == .swimming
        activeSwimSpec = Self.swimSpec(from: recovered.workoutConfiguration)
        swimProgress = WatchSwimProgress(poolLengthMeters: activeSwimSpec?.poolLengthMeters)
        swimWaterLockPending = isSwimSession
        if isSwimSession {
            cardioSessionStart = recovered.startDate
            cardioOwnsSession = true
            if let quantity = recoveredBuilder.statistics(for: HKQuantityType(.distanceSwimming))?.sumQuantity() {
                apply(CollectedSample(swimmingDistanceMeters: quantity.doubleValue(for: .meter())))
            }
        }
        sessionStart = recovered.startDate ?? Date()
        // Restore Watch cardio ownership from its durable record, then finalize it if overdue.
        if restoreCardioInactivity(), !isActive { return }
        recoverRoute()
        // An overdue inactivity record finalizes at its STORED deadline before anything resumes.
        reconcileWatchStrengthInactivity()
        if case .endNow(let startedAt) = WatchSessionOwnership.backgroundVerdict(
            startedAt: sessionStart, ownedByPhone: phoneRequestID != nil,
            inactivityDeadline: strengthInactivity.record?.deadline) {
            endAbandonedSession(startedAt: startedAt)
            return
        }
        if recovered.state == .running {
            startHeartRatePolling()
            sendHeartRateToPhoneSoon()
            enablePendingSwimWaterLock()
        } else if recovered.state == .paused, workoutType == "strength" {
            // Observational only: label the pause as recovered; never resume here.
            strengthPause.recoveredPaused()
        }
    }

    static func planState(_ state: HKWorkoutSessionState) -> WatchRecoveredSessionPlan.SessionState {
        switch state {
        case .running: return .running
        case .paused: return .paused
        case .stopped: return .stopped
        case .ended: return .ended
        default: return .other
        }
    }

    enum PersistedWorkoutKey {
        static let active = "watch.activeWorkout.active"
        static let type = "watch.activeWorkout.type"
        static let monitoring = "watch.activeWorkout.monitoring"
        static let phoneRequestID = "watch.activeWorkout.phoneRequestID"
    }

    func persistWorkoutMetadata(type: String, monitoring: Bool) {
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: PersistedWorkoutKey.active)
        defaults.set(type, forKey: PersistedWorkoutKey.type)
        defaults.set(monitoring, forKey: PersistedWorkoutKey.monitoring)
        if let phoneRequestID {
            defaults.set(phoneRequestID, forKey: PersistedWorkoutKey.phoneRequestID)
        } else {
            defaults.removeObject(forKey: PersistedWorkoutKey.phoneRequestID)
        }
    }

    func clearPersistedWorkoutMetadata() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: PersistedWorkoutKey.active)
        defaults.removeObject(forKey: PersistedWorkoutKey.type)
        defaults.removeObject(forKey: PersistedWorkoutKey.monitoring)
        defaults.removeObject(forKey: PersistedWorkoutKey.phoneRequestID)
        defaults.removeObject(forKey: Self.phoneWorkoutSessionIDKey)
        defaults.removeObject(forKey: Self.phoneCaptureEpochKey)
    }

    static func rawType(for activity: HKWorkoutActivityType) -> String {
        switch activity {
        case .boxing: return "boxing"
        case .highIntensityIntervalTraining: return "hiit"
        case .running: return "run"
        case .cycling: return "cycle"
        case .swimming: return "swim"
        case .walking: return "walk"
        case .rowing: return "rowing"
        case .elliptical: return "elliptical"
        case .stairClimbing: return "stairClimber"
        case .cardioDance: return "dance"
        case .yoga: return "yoga"
        case .mindAndBody: return "meditation"
        case .other: return "other"
        default: return "strength"
        }
    }
}

// MARK: - Sessions nobody owns (field test 2026-10-03)

extension WatchWorkoutManager {
    /// Whether the running session belongs to something the user can see.
    func sessionOwnership(hasResumableStrength: Bool, now: Date = Date()) -> WatchSessionOwnership.Verdict {
        WatchSessionOwnership.verdict(.init(
            isRunning: isActive || isMonitoring,
            startedAt: sessionStart,
            workoutType: workoutType,
            workoutScreenVisible: workoutScreensVisible > 0 || cardioSessionStart != nil,
            ownedByPhone: phoneRequestID != nil || phoneLaunchPendingSince != nil,
            hasResumableStrength: hasResumableStrength,
            inactivityDeadline: strengthInactivity.record?.deadline), now: now)
    }

    /// Ends a session left recording for no one, and leaves a notice for Today.
    func endAbandonedSession(startedAt: Date) {
        abandonedSessionNotice = startedAt
        stopWorkout(save: false)
    }

    func workoutScreenAppeared() { workoutScreensVisible += 1 }
    func workoutScreenDisappeared() { workoutScreensVisible = max(0, workoutScreensVisible - 1) }
}

/// Exactly-once gate so a mirroring completion cannot start collection twice.
@MainActor
private final class MirrorStartGate {
    private var claimed = false
    func claim() -> Bool {
        defer { claimed = true }
        return !claimed
    }
}
