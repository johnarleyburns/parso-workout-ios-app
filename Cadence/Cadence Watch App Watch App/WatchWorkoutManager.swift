import Foundation
import SwiftData
import HealthKit
import WatchConnectivity
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

@Observable
@MainActor
final class WatchWorkoutManager: NSObject {

    // Updated by the heart-rate polling extension and the HealthKit/Bluetooth paths.
    var currentBPM: Double?
    var lastCardioInactivityReconcile = Date.distantPast
    var isActive: Bool = false
    var isMonitoring: Bool = false
    var workoutType: String?
    var workoutStartError: String?

    var hrSource: HRSource {
        get { HRSource(rawValue: hrSourceRaw) ?? .appleWatch }
        set { hrSourceRaw = newValue.rawValue }
    }

    // Written only by WatchWorkoutManager+HealthAuthorization.
    var hrAuthorized: Bool = false
    var workoutShareAuthorized: Bool = false
    /// Whether the first-screen Heart Rate Access boundary is showing. Driven by
    /// HealthKit's request status; see `WatchHealthAuthorizationGate`.
    var healthAuthorizationGateActive: Bool
    var healthPromptDismissedThisLaunch = false
    var healthAuthorizationFlowStarted = false
    /// WatchConnectivity activation and workout recovery run once per process,
    /// even if the boundary reappears after HealthKit answers.
    @ObservationIgnored var launchSyncStarted = false
    var bleState: BLEConnectionState? = nil
    var bleBattery: Int? = nil
    @ObservationIgnored var strapPagesShown = 0

    private(set) var elapsed: TimeInterval = 0
    private(set) var avgHeartRate: Double?
    var maxHeartRate: Double?
    private(set) var distanceMeters: Double = 0
    var heartRateEnabled: Bool = true
    var gpsEnabled: Bool = false
    var savedSummary: SavedWorkoutSummary?
    var currentHRSamplesForSummary: [HRSamplePoint] {
        // Samples are stamped by wall clock, so a pause must not cut off the last ones.
        hrRecorder.finalSamples(duration: cardioSessionStart.map { Date().timeIntervalSince($0) } ?? effectiveElapsed)
    }
    var finalizedStrengthCapture: FinalizedStrengthHRCapture?
    var phoneSyncState: WatchSync.Status = .idle; var lastPhoneSyncError: String?
    var lastPhoneSyncAt: Date? = UserDefaults.standard.object(forKey: "watch.lastPhoneSyncAt") as? Date
    var todayPlan: WatchSync.TodayPlan?
    var weekSummary: WatchSync.WeekSummary?  // This Week page, from the phone
    var recentPartnerNames: [String] = []
    var pendingCustomExercises: [WatchSync.CustomExercise] = []; var pendingCustomRoutines: [WatchSync.CustomRoutine] = []
    var cardioHistoryRevision = 0 // bumped only after durable persistence
    var customExercisesUpdatedAt = Date.distantPast; var customRoutinesUpdatedAt = Date.distantPast
    /// Background custom-exercise writes run one at a time, so two quick
    /// replays of a new list can't both insert the same exercise.
    @ObservationIgnored var customExerciseApplyTask: Task<Void, Never>?
    @ObservationIgnored var customExerciseApplyingFingerprint: String?
    @ObservationIgnored var customRoutineApplyTask: Task<Void, Never>?; @ObservationIgnored var customRoutineApplyingFingerprint: String?
    var pendingCardioCompletions: [WatchCardioCompletion] = []
    var weekLocalOverlays: [WatchWeekLocalOverlay] = []; @ObservationIgnored let weekOverlayStore = WatchWeekLocalOverlayStore()
    struct SavedWorkoutSummary {
        let duration: TimeInterval, avgHR: Double?, maxHR: Double?, distanceMeters: Double
        let hrSamples: [HRSamplePoint]; let endedAt: Date
        init(duration: TimeInterval, avgHR: Double?, maxHR: Double?, distanceMeters: Double,
             hrSamples: [HRSamplePoint] = [], endedAt: Date = Date()) {
            self.duration = duration; self.avgHR = avgHR; self.maxHR = maxHR; self.endedAt = endedAt
            self.distanceMeters = distanceMeters; self.hrSamples = hrSamples
        }
    }
    private var hrSourceRaw: String {
        get { UserDefaults.standard.string(forKey: "watch.hrSource") ?? HRSource.appleWatch.rawValue }
        set { UserDefaults.standard.set(newValue, forKey: "watch.hrSource") }
    }
    let store = HKHealthStore(); let route = WatchRouteRecorder()
    var session: HKWorkoutSession?
    var builder: HKLiveWorkoutBuilder?
    // Internal so the dedicated polling extension can own timer lifecycle.
    @ObservationIgnored var hrPollTimer: Timer?
    /// The single pending heart-rate relay timer (a delayed reading or the
    /// next heartbeat); see WatchWorkoutManager+HeartRatePolling.
    @ObservationIgnored var relayTimer: Timer?
    /// Bumped by every start and stop, so a stale authorization can't begin a session.
    @ObservationIgnored var startGeneration = 0
    @ObservationIgnored var relaySchedule = WatchHRRelaySchedule()
    /// Newest real measurement (its own end time) for the phone relay.
    @ObservationIgnored var lastObservedReading: (bpm: Double, end: Date, isHealthKit: Bool)?
    /// Whether the app is active (screen on, in front); gates the 1 s display refresh.
    @ObservationIgnored var displayActive = true
    /// Set while a phone-launched workout waits for the phone's command to name it.
    @ObservationIgnored var phoneLaunchPendingSince: Date?; @ObservationIgnored var unclaimedHR = WatchHRUnclaimedBuffer()
    @ObservationIgnored var recoveryInFlight = false
    var ble: WatchHeartRateBLE?
    var sessionStart: Date?
    /// Wall-clock start of the cardio session the user began on the Watch. Kept
    /// separate from `sessionStart`, which can belong to a phone-started
    /// strength workout that shares the single `HKWorkoutSession` for live HR.
    var cardioSessionStart: Date?
    /// True when the active `HKWorkoutSession` was started by this cardio
    /// session; false when the cardio is layered over another workout, so
    /// ending it must not tear that session down.
    var cardioOwnsSession = false
    var phoneRequestID: String?
    var isPhoneOwnedWorkoutActive: Bool {
        WatchPhoneWorkoutPresentation.shouldShow(isActive: isActive, phoneRequestID: phoneRequestID)
    }
    var phoneCaptureEpoch: UUID? // adopted from the start command
    var phoneWorkoutSessionID: UUID? // paired with phoneRequestID; see +HeartRateOutbox
    @ObservationIgnored var lastOutboxFlushUptime: TimeInterval = 0
    @ObservationIgnored var lastMirrorRestartUptime: TimeInterval = 0
    /// Watch-started strength completion HR: its own durable chunk journal, independent of phone-launch identity.
    @ObservationIgnored lazy var strengthCompletionOutbox = WatchStrengthCompletionOutbox(
        outbox: WatchHeartRateOutbox(store: WatchOutboxStores.strengthCompletion(), transport: WatchWCHeartRateTransport()))
    @ObservationIgnored lazy var hrOutbox = WatchHeartRateOutbox(store: WatchOutboxStores.heartRate(), transport: WatchWCHeartRateTransport())
    /// Workout screens on show (strength, cardio, intervals). A running session with none of these,
    /// no phone workout and no resumable lift is recording for no one; see `WatchSessionOwnership`.
    var workoutScreensVisible = 0
    /// When a session left recording since this date was ended automatically; Today says so once.
    var abandonedSessionNotice: Date? = UserDefaults.standard.object(forKey: "watch.abandonedSessionNotice") as? Date {
        didSet { UserDefaults.standard.set(abandonedSessionNotice, forKey: "watch.abandonedSessionNotice") }
    }
    /// Strength inactivity watchdog state (+StrengthInactivity); the durable record is the truth.
    @ObservationIgnored var inactivityTask: Task<Void, Never>?; @ObservationIgnored var inactivityFinishing = false; @ObservationIgnored var strengthModelContainer: ModelContainer?
    var strengthInactivityNotice: WatchStrengthInactivityNotice? = WatchStrengthInactivityStore().loadNotice(); var strengthInactivityEndedSessionID: UUID?
    /// Cardio inactivity (+CardioInactivity): the durable record is the truth, the task is best-effort.
    @ObservationIgnored var cardioInactivityTask: Task<Void, Never>?; @ObservationIgnored var cardioInactivityFinishing = false
    /// True while the Watch cardio session is paused by the inactivity policy; drives the Resume banner.
    var cardioAutoPaused = false
    var cardioInactivityNotice: WatchCardioInactivityNotice? = UserDefaultsWatchCardioInactivityStore().loadNotice()
    var accumulatedHR: Double = 0
    var hrCount: Int = 0
    /// Durable deduplicated HR series (callbacks, polls, BLE); cleared only at workout end/discard/cardio start.
    var hrRecorder = WatchHeartRateSampleRecorder()
    var elapsedTracker = ElapsedTimeTracker(); var pauseIntent = WatchPauseIntent()
    var strengthPause = StrengthPauseProvenance()
    var watchAppSettings: AppSettings? {
        didSet {
            if let pendingApplicationContext {
                applySettingsContext(pendingApplicationContext)
                self.pendingApplicationContext = nil
            }
        }
    }
    var pendingApplicationContext: [String: Any]?
    /// Orders snapshot commits; the envelope always travels with its decoded snapshot.
    var syncCommitCoordinator = WatchSyncCommitCoordinator(
        appliedRevision: WatchWorkoutManager.loadAppliedSyncRecord()?.revision ?? 0)
    var awaitingSyncCommit: AwaitingSyncCommit?
    @ObservationIgnored var durableCommitEnvelopeID: UUID?
    @ObservationIgnored var syncModelContainer: ModelContainer?

    let simulatesHealthKit: Bool

    @ObservationIgnored let coachSuggestionCoordinator = WatchCoachSuggestionCoordinator(store: UserDefaultsWatchCoachSuggestionStore())
    var coachSuggestionEnvelope: WatchCoachSuggestionEnvelope?; var coachHistoryState = WatchCoachHistoryState()
    var mesocycleMirrorRevision: String?; @ObservationIgnored var lastMesocycleMirrorSyncRequest: String?
    var cardioSuggestionEnvelope: WatchCardioSuggestionEnvelope?
    @ObservationIgnored var coachClock: @Sendable () -> Date = { Date() }; @ObservationIgnored var localHistoryObserver: NSObjectProtocol?
    init(simulatesHealthKit: Bool = false) {
        self.simulatesHealthKit = simulatesHealthKit
        self.healthAuthorizationGateActive = WatchHealthAuthorizationGate.initialGateActive()
        super.init()
        pendingCardioCompletions = Self.loadPendingCardioCompletions(); refreshWeekLocalOverlays()
        startCoachSuggestionLifecycle(); restoreCardioSuggestion(); loadMesocycleMirrorRevisionInBackground()
    }

    var wcSession: WCSession? { WCSession.isSupported() ? WCSession.default : nil }

    func activateWCSession() {
        guard let session = wcSession else { return }
        session.delegate = self
        session.activate()
        flushPendingCardioCompletions()
    }

    @discardableResult
    func startWorkout(type rawType: String, cardioType: CardioType? = nil,
                      spec: WorkoutConfigurationSpec? = nil, phoneRequestID: UUID? = nil,
                      phoneWorkoutSessionID: UUID? = nil, captureEpoch: UUID? = nil) -> Bool {
        guard !isActive, !isMonitoring else { return false }
        // A record left by an earlier Watch cardio must never pause or end this workout.
        settleOrphanCardioRecord()
        workoutStartError = nil
        finalizedStrengthCapture = nil
        // A fresh start owns its HR/timing state; nothing from an earlier
        // (including automatically ended) workout may leak into this one.
        accumulatedHR = 0
        hrCount = 0
        hrRecorder.reset()
        maxHeartRate = nil
        currentBPM = nil
        savedSummary = nil
        sessionStart = nil
        elapsedTracker.reset()
        strengthPause.clear()
        // Only `startPhoneLaunchedWorkout` marks a start as awaiting the phone.
        phoneLaunchPendingSince = nil
        let resolvedSpec = spec ?? WorkoutConfigurationSpec(for: rawType)
        self.phoneRequestID = phoneRequestID?.uuidString
        bindPhoneWorkoutSession(phoneRequestID == nil ? nil : phoneWorkoutSessionID, captureEpoch: captureEpoch)
        heartRateEnabled = resolvedSpec.heartRateEnabled
        gpsEnabled = resolvedSpec.usesGPS
        workoutType = rawType
        isActive = true; isMonitoring = false
        persistWorkoutMetadata(type: rawType, monitoring: false)
        publishComplicationState()
        let activity = Self.activityType(for: rawType)
        if simulatesHealthKit { sessionStart = Date(); beginSession(activity: activity, spec: resolvedSpec); return true }
        startGeneration &+= 1
        let generation = startGeneration
        Task {
            let authorized = await requestWorkoutAuthorization()
            // A stop (or a newer start) while authorization was pending owns
            // the state now; beginning here would leave an untracked session.
            guard generation == startGeneration, isActive else { return }
            guard authorized else {
                workoutStartError = String(localized: "Health workout access is required. Enable it and try starting the swim again.")
                isActive = false; self.phoneRequestID = nil
                clearPersistedWorkoutMetadata()
                return
            }
            beginSession(activity: activity, spec: resolvedSpec)
        }
        return true
    }

    /// Starts the cardio timing clock and clears heart-rate accounting so the
    /// cardio summary carries only its own samples, not the strength session's.
    func beginCardioSession(ownsSession: Bool) {
        cardioSessionStart = Date()
        cardioOwnsSession = ownsSession
        accumulatedHR = 0; hrCount = 0; hrRecorder.reset(); maxHeartRate = nil; startRoute()
    }

    func startMonitoringSession() {
        guard !isActive, !isMonitoring else { return }
        phoneRequestID = nil
        phoneLaunchPendingSince = nil
        isMonitoring = true; workoutType = "monitoring"
        persistWorkoutMetadata(type: "monitoring", monitoring: true)
        if simulatesHealthKit { sessionStart = Date(); beginSession(activity: .other); return }
        startGeneration &+= 1
        let generation = startGeneration
        Task {
            let authorized = await requestWorkoutAuthorization()
            guard generation == startGeneration, isMonitoring else { return }
            guard authorized else {
                isMonitoring = false
                clearPersistedWorkoutMetadata()
                return
            }
            beginSession(activity: .other)
        }
    }

    func stopMonitoringSession() {
        guard isMonitoring else { return }
        stopWorkout(save: false)
    }
    func stopWorkout(save: Bool = true, endDate: Date = Date()) {
        guard isActive || isMonitoring else {
            phoneRequestID = nil; endStrengthInactivityTracking()
            clearPersistedWorkoutMetadata()
            // Never leave a session HealthKit is still running just because our flags say idle.
            if let s = session {
                builder?.discardWorkout()
                s.end()
                session = nil; builder = nil
            }
            return
        }
        // Read the durable cardio pause record before clearing it below: the
        // HealthKit session's wall clock includes manual pauses.
        let completedCardioDuration = cardioSessionStart == nil ? nil : cardioElapsed
        clearPersistedWorkoutMetadata()
        endStrengthInactivityTracking()
        endCardioInactivityTracking()
        if save {
            elapsed = completedCardioDuration ?? effectiveElapsed
            let avg: Double? = hrCount > 0 ? (accumulatedHR / Double(hrCount)) : nil
            savedSummary = SavedWorkoutSummary(duration: elapsed, avgHR: avg, maxHR: maxHeartRate,
                                               distanceMeters: measuredDistanceMeters,
                                               hrSamples: completedCardioDuration == nil ? hrRecorder.finalSamples(duration: elapsed) : currentHRSamplesForSummary,
                                               endedAt: endDate)
        }
        let b = builder; let s = session
        hrPollTimer?.invalidate(); hrPollTimer = nil
        stopHeartRateRelay()
        phoneLaunchPendingSince = nil
        startGeneration &+= 1
        builder = nil; session = nil
        ble?.disconnect(); ble = nil; currentBPM = nil
        isActive = false; isMonitoring = false; workoutType = nil; bleState = nil
        phoneRequestID = nil; publishComplicationState()
        endPhoneWorkoutJournal()
        sessionStart = nil; cardioSessionStart = nil; cardioOwnsSession = false
        accumulatedHR = 0; hrCount = 0
        hrRecorder.reset()
        isSwimSession = false; isOutdoorSession = false
        activeSwimSpec = nil; swimWaterLockPending = false
        heartRateEnabled = true; gpsEnabled = false
        elapsed = 0; avgHeartRate = nil; maxHeartRate = nil; distanceMeters = 0
        elapsedTracker.reset()
        strengthPause.clear()
        if let b { finishHealthWorkout(b, save: save, endDate: endDate) } else { _ = route.stop() }
        // End the session even when its builder is gone, or it records indefinitely.
        s?.end()
    }

    func liveSummary() -> (duration: TimeInterval, avgHR: Double?, maxHR: Double?, distanceMeters: Double) {
        elapsed = cardioSessionStart != nil ? cardioElapsed : effectiveElapsed
        let avg: Double? = hrCount > 0 ? (accumulatedHR / Double(hrCount)) : nil
        return (elapsed, avg, maxHeartRate, measuredDistanceMeters)
    }

    func resetSavedSummary() { savedSummary = nil }
    // MARK: Helpers

    var manualLapCount: Int = 0
    var autoLapCount: Int = 0
    var isSwimSession: Bool = false
    var activeSwimSpec: WorkoutConfigurationSpec?
    var swimProgress = WatchSwimProgress(poolLengthMeters: nil)
    var swimWaterLockPending = false
    var race = WatchRaceStore.load() { didSet { WatchRaceStore.save(race) } }
    var isOutdoorSession: Bool = false

    func incrementManualLap() { manualLapCount += 1; route.markLap(distanceMeters: measuredDistanceMeters) }
    func togglePause() {
        guard let s = session else { return }
        if toggleCardioPauseIfTracked(s) { return }
        if workoutType == "strength" { userToggleStrengthPause(origin: .userControl); return }
        guard s.state == .running || s.state == .paused else { return }
        pauseIntent.request(pause: !isPaused)
        if isPaused { s.pause(); elapsedTracker.startPause() } else { s.resume(); elapsedTracker.resume() }
    }
    var isPaused: Bool { pauseIntent.isPaused(sessionIsPaused: session?.state == .paused) }

    /// A poll is a visible physiological reading, so it must be reflected in
    /// the saved aggregate and sample history as well as the live display.
    func applyPolledHeartRate(_ bpm: Double, sampleEnd: Date? = nil) {
        guard isActive || isMonitoring, usesWristHeartRate, bpm > 0 else { return }
        currentBPM = bpm
        recordCardioHeartRate(bpm, sampleEnd: sampleEnd)
        accumulatedHR += bpm
        hrCount += 1
        if maxHeartRate == nil || bpm > (maxHeartRate ?? 0) { maxHeartRate = bpm }
        recordHeartRateSample(bpm, sampleEnd: sampleEnd, replacingDuplicate: true)
        relayReading(bpm, endingAt: sampleEnd)
    }

    /// The values one `HKLiveWorkoutBuilder` callback carries, extracted on
    /// HealthKit's own queue so nothing non-`Sendable` crosses into the main
    /// actor. The delegate boundary is kept in WatchWorkoutManagerHealthKit.
    struct CollectedSample: Sendable {
        var builderID: ObjectIdentifier?
        var bpm: Double?
        var distanceMeters: Double?
        var cadence: Double?, power: Double?
        var swimmingDistanceMeters: Double?
        /// End of `bpm`'s HealthKit sample; identifies a reading the relay already sent.
        var bpmSampleEnd: Date?
    }

    /// Applies one builder callback's values on the main actor.
    func apply(_ sample: CollectedSample) {
        guard isActive || isMonitoring else { return }
        reconcileCardioInactivityIfDue()
        if let id = sample.builderID, builder.map(ObjectIdentifier.init) != id { return }
        if let bpm = sample.bpm, usesWristHeartRate {
            currentBPM = bpm
            accumulatedHR += bpm
            hrCount += 1
            recordHeartRateSample(bpm, sampleEnd: sample.bpmSampleEnd)
            recordCardioHeartRate(bpm, sampleEnd: sample.bpmSampleEnd)
            if maxHeartRate == nil || bpm > (maxHeartRate ?? 0) { maxHeartRate = bpm }
            relayReading(bpm, endingAt: sample.bpmSampleEnd)
        }
        if let meters = isSwimSession ? sample.swimmingDistanceMeters : sample.distanceMeters, meters.isFinite, meters >= 0 {
            if isSwimSession {
                swimProgress.update(distanceMeters: meters)
                autoLapCount = swimProgress.lapCount ?? 0
            }
            distanceMeters = isSwimSession ? swimProgress.distanceMeters : meters
            if !isSwimSession { recordCardioEvidence(.distance(totalMeters: meters)) }
        }
        route.addSensors(cadence: sample.cadence, power: sample.power)
        if let sessionStart { elapsed = Date().timeIntervalSince(sessionStart) }; updateSplits()
    }
    /// The workout session failed; tear everything down (main actor).
    func handleSessionFailure() { stopWorkout(save: false) }
}
