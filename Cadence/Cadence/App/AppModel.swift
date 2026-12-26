import Foundation
import SwiftUI
import Observation
import SwiftData
import WatchConnectivity
import HealthKit
import CoreData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import os
import CadencePhoneFeatures

/// Central dependency container injected through the environment. Chooses real
/// platform services or deterministic fakes based on launch arguments so the
/// app is fully UI-testable on the simulator (which has no Health/BLE/GPS data).
///
/// Also contains the phone-side WCSession plumbing for live Apple Watch HR
/// relay. The watch companion app ships embedded in the phone archive (Phase 0).
///
/// WCSession activation is deferred to `activateWCSession()`, called from
/// `CadenceApp.task{}` so it never blocks app launch.
@MainActor @Observable
final class AppModel: NSObject, @unchecked Sendable {
    private static let liveWatchHREnabled = true
    private static let performanceLog = OSLog(subsystem: "guru.parso.cladiron", category: "AppPerformance")
    /// WatchConnectivity's application-context write can synchronously cross
    /// into the paired device. Keep that IPC off the main actor so a visible
    /// "Syncing to Watch" toast never coincides with a frozen Home screen.
    private static let watchContextQueue = DispatchQueue(
        label: "guru.parso.cladiron.watch-context",
        qos: .utility)

    enum HealthSyncStatus: Equatable, Sendable {
        case idle
        case syncing
        case completed(Date, insertedCount: Int)
        case failed(String)

        var isInProgress: Bool {
            if case .syncing = self { return true }
            return false
        }

        var detailText: String {
            switch self {
            case .idle: return String(localized: "Not run yet")
            case .syncing: return String(localized: "Checking Apple Health…")
            case .completed(_, let insertedCount):
                return insertedCount == 0
                    ? String(localized: "Checked; no new workouts")
                    : String(localized: "Imported \(insertedCount) workouts")
            case .failed(let message): return String(localized: "Couldn’t check Apple Health: \(message)")
            }
        }
    }

    enum HealthRestoreStatus: Equatable, Sendable {
        case idle
        case restoring
        case completed(Date, HealthRestoreApplyReport)
        case failed(String)

        var isInProgress: Bool {
            if case .restoring = self { return true }
            return false
        }

        var detailText: String {
            switch self {
            case .idle: return String(localized: "Not run yet")
            case .restoring: return String(localized: "Restoring from Apple Health…")
            case .completed(_, let report):
                return String(localized: "Restored \(report.inserted + report.replaced) · \(report.summariesOnly) summary-only")
            case .failed(let message): return String(localized: "Restore paused: \(message)")
            }
        }
    }

    let health: HealthDataProviding
    let healthBackup: HealthBackupCoordinator
    let phoneWorkoutMirror = PhoneWorkoutMirror()
    /// The single paused-and-minimized cardio session (reopened from Today).
    let parkedCardio = ParkedCardioStore()
    /// Durable owner of iPhone cardio inactivity (not a view): reconciles parked,
    /// minimized and backgrounded recorders at their original deadlines.
    @ObservationIgnored let phoneCardio = PhoneCardioInactivityCoordinator(
        store: UserDefaultsPhoneLiveCardioStore())
    @ObservationIgnored var phoneCardioContexts: [UUID: PhoneCardioContext] = [:]
    @ObservationIgnored weak var phoneCardioSettings: AppSettings?
    @ObservationIgnored var phoneCardioLastBPM: Double?
    /// Set when a workout was auto-ended while no view was showing it.
    var autoEndedCardio: AutoEndedCardio?
    /// A phone workout the previous run of the app never finished.
    var interruptedCardio: CardioJournalEntry?
    @ObservationIgnored var lastCardioJournalAt = Date.distantPast
    /// True while a live cardio view is on screen to claim an auto-ended summary.
    @ObservationIgnored var phoneCardioHasLiveView = false
    var phoneCardioModelContainer: ModelContainer? { _modelContainer }
    let hrm: HeartRateMonitor
    /// What the open start page picked for heart rate.
    var heartRateStart = HeartRateStartChoice()
    let location: LocationTracker

    /// Whether the Apple Watch is actively streaming HR (FR-8).
    private(set) var watchActive: Bool = false
    /// True from the user's request until the Watch produces a live sample or
    /// the connection attempt fails. This keeps the HR gate honest while
    /// WatchConnectivity activates or the Watch launches its workout session.
    private(set) var watchStartInProgress: Bool = false
    /// When set, the watch was told to start but never confirmed.
    private(set) var watchError: String?
    let watchHRRelay: WatchHRRelay
    private var watchTimeout: Timer?
    /// Handshake state for the current phone-owned Watch-HR connection.
    private(set) var watchHRConnection = WatchHRConnection()
    @ObservationIgnored private var watchReconcileTimer: Timer?
    @ObservationIgnored private var lastWatchStartCommand: WatchHRCommand?
    /// Raw workout type sent to the Watch for the current connection identity;
    /// reconciliation compares the Watch report against this exact type.
    @ObservationIgnored private var watchHRExpectedWorkoutType: String?
    /// Stop commands captured before WCSession finished activating. They are
    /// delivered in order as soon as activation completes, so an inactivity
    /// end during launch/recovery cannot leave the Watch workout running.
    @ObservationIgnored private var pendingWatchStopCommands: [WatchHRCommand] = []
    @ObservationIgnored private let watchHRLog = Logger(subsystem: "guru.parso.cladiron", category: "watch-hr")
    /// Monotonic stamp shared by immediate and guaranteed-background control
    /// messages. The Watch uses it to ignore a delayed stop from an older
    /// workout after a newer workout has already begun.
    private var lastWatchHRCommandIssuedAt = UserDefaults.standard.double(forKey: "watchHR.lastCommandIssuedAt")
    /// When a `start_workout` is rejected `.alreadyActive`, this is armed for the
    /// 1.2 s teardown window so the stop-then-retry-once fires only while the
    /// user is still on the HR screen (any new start/stop disarms it).
    private var watchRetryArmed = false
    /// The start request still waiting for the Watch's first answer. Both the
    /// immediate reply and the Watch's answer to the queued copy (the only
    /// answer a Watch app the phone launched can give) may arrive; the first
    /// decides retry or failure, and later ones only confirm.
    private struct PendingWatchStart {
        let requestID: UUID
        let retryType: String
        let allowsRetry: Bool
    }
    @ObservationIgnored private var pendingWatchStart: PendingWatchStart?
    /// A start tapped during WCSession activation is held until activation has
    /// completed. Sending before activation is silently dropped by some OS
    /// releases, which used to leave the HR gate waiting forever.
    private var pendingWatchStartType: String?

    /// Cached once at launch — avoids hitting `WCSession.default.isWatchAppInstalled`
    /// (a synchronous IPC call) from SwiftUI body evaluation.
    private(set) var watchAppInstalled: Bool = false
    /// Truthful Watch sync status. `upToDate` only follows a matching Watch acknowledgement;
    /// a local `updateApplicationContext` success is merely queued/awaiting.
    private(set) var watchSyncState: WatchSyncState = .activating
    /// Last time the Watch *confirmed* applying a snapshot (never a local write time).
    var lastWatchSyncAt: Date? { watchSyncTracker.lastConfirmedAt }
    /// Legacy pre-handshake "synced" timestamps were local writes; they migrate to unconfirmed.
    private let watchSyncTracker = WatchSyncTracker(
        store: UserDefaultsWatchSyncLedgerStore(),
        legacyLastSyncAt: UserDefaults.standard.object(forKey: "settings.lastWatchSyncAt") as? Date)
    @ObservationIgnored private var watchReconcileTask: Task<Void, Never>?
    private static let watchSyncLog = Logger(subsystem: "guru.parso.cladiron", category: "watch-sync")
    private let watchSessionDelegate: WatchSessionDelegateProxy
    /// Watch payload writes must not be kicked off while the iPhone is
    /// backgrounded. Those writes used to outlive the WatchConnectivity
    /// callback and were the last app-owned work in the RUNNINGBOARD
    /// 0xdead10cc crash stack.
    private var applicationIsActive = false
    private static let pendingWatchImportKey = "watch.pendingImports.v1"

    /// Last time we ingested HealthKit workouts (FR-2.1), persisted across runs.
    var healthSyncStatus: HealthSyncStatus = .idle
    var healthRestoreStatus: HealthRestoreStatus = .idle
    /// Published while Home recomputes its ephemeral coach projection so the
    /// operation is visible in Settings → Transparency & Control without
    /// inserting transient content into the Home layout.
    var coachRefreshInProgress = false

    /// UI-only "last checked" time; never filters HealthKit reads.
    var lastHealthCheckedAt: Date? {
        get { (UserDefaults.standard.object(forKey: SettingsKey.lastHealthSync) as? Double).map { Date(timeIntervalSince1970: $0) } }
        set { UserDefaults.standard.set(newValue?.timeIntervalSince1970, forKey: SettingsKey.lastHealthSync) }
    }

    /// Re-reads Cladiron-authored Health objects and applies the pure conflict
    /// policy to the local store. This is safe to repeat and intentionally does
    /// not report "no history" as an error because HealthKit can hide read data
    /// when its permission is disabled.
    func restoreHealthBackups() async {
        guard !healthRestoreStatus.isInProgress, let container = _modelContainer else { return }
        healthRestoreStatus = .restoring
        do {
            let incoming = await health.readHealthBackups(since: nil)
            let context = ModelContext(container)
            let local: [HealthRestoreLocalState] =
                (try context.fetch(FetchDescriptor<WorkoutSession>())).map {
                    HealthRestoreLocalState(kind: .strengthSession, id: $0.id,
                                            updatedAt: $0.updatedAt,
                                            healthObjectID: $0.healthKitWorkoutUUID,
                                            isDeleted: $0.deletedAt != nil)
                }
                + (try context.fetch(FetchDescriptor<CardioWorkout>())).map {
                    HealthRestoreLocalState(kind: .cardioWorkout, id: $0.id,
                                            updatedAt: $0.updatedAt,
                                            healthObjectID: $0.healthKitWorkoutUUID,
                                            isDeleted: $0.deletedAt != nil)
                }
                + (try context.fetch(FetchDescriptor<Assessment>())).map {
                    HealthRestoreLocalState(kind: .assessment, id: $0.id,
                                            updatedAt: $0.updatedAt)
                }
            let plan = HealthBackupRestorePlanner.plan(incoming: incoming, local: local)
            let report = try WorkoutRepository.applyHealthRestore(plan, in: context)
            healthRestoreStatus = .completed(Date(), report)
            if report.inserted > 0 || report.replaced > 0 {
                NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
            }
        } catch {
            healthRestoreStatus = .failed(error.localizedDescription)
        }
    }

    /// One-time follow-up to the launch copy of the retired single store. The
    /// old interactive upgrade queued a HealthKit backfill before switching
    /// stores; the launch copy records that the backfill is still owed.
    /// HealthKit's sync identifiers make a repeat safe, and the marker is
    /// removed only after every row has been queued.
    func finishLegacyStoreUpgrade(container: ModelContainer, settings: AppSettings) async {
        let directory = CadenceStore.applicationSupportDirectory()
        let marker = directory.appendingPathComponent(
            StoreMigrationRuntime.pendingHealthBackfillFileName)
        guard FileManager.default.fileExists(atPath: marker.path) else { return }
        guard settings.autoSaveHealth else { return }
        // Never consume the marker from the in-memory recovery container.
        guard container.configurations.contains(where: { !$0.isStoredInMemoryOnly }) else { return }
        guard await health.requestAuthorization() == .authorized else { return }
        let context = ModelContext(container)
        guard (try? await healthBackup.enqueueMigrationBackfill(from: context)) != nil else { return }
        try? FileManager.default.removeItem(at: marker)
    }

    @MainActor
    override init() {
        let healthProvider: HealthDataProviding = HealthKitProvider()
        self.health = healthProvider
        self.healthBackup = HealthBackupCoordinator(health: healthProvider)

        self.hrm = HeartRateMonitor()
        self.location = LocationTracker()
        self.watchHRRelay = WatchHRRelay()
        self.watchSessionDelegate = WatchSessionDelegateProxy()

        super.init()
        self.watchSessionDelegate.owner = self
        location.onUpdate = { [weak self] in
            // Core Location calls back on the main thread that made the manager.
            MainActor.assumeIsolated {
                self?.journalPhoneCardio()
                self?.announceSplitIfDue()
            }
        }
        location.onMovedWhilePaused = { [weak self] in
            MainActor.assumeIsolated { self?.remindThatWorkoutIsPaused() }
        }
        phoneWorkoutMirror.onData = { [weak self] chunks in self?.handleMirroredHeartRate(chunks) }
        (health as? HealthKitProvider)?.installWorkoutMirroringStartHandler { [weak self] session in
            Task { @MainActor [weak self] in self?.phoneWorkoutMirror.attach(session) }
        }
    }

    // MARK: Watch HR relay (FR-8)

    /// Is the Apple Watch available to stream HR? Uses cached value to avoid
    /// synchronous IPC calls from SwiftUI body evaluation.
    var watchAvailable: Bool {
        Self.liveWatchHREnabled && watchAppInstalled
    }

    /// A user-facing description of the current Watch connection step. The HR
    /// gate shows this beside a spinner so a slow WatchConnectivity handoff
    /// never looks like a frozen screen.
    var watchConnectionStatus: String {
        if let watchError { return watchError }
        switch watchHRRelay.state {
        case .launchingWatchApp:
            return String(localized: "Opening Cladiron on your Apple Watch…")
        case .connecting:
            return String(localized: "Connecting to your Apple Watch…")
        case .waitingForSample:
            return String(localized: "Apple Watch connected · waiting for the first heart-rate reading…")
        case .live:
            return String(localized: "Live heart rate from Apple Watch")
        case .timedOut(let message), .failed(let message):
            return message
        case .unavailable(let reason):
            if watchStartInProgress { return String(localized: "Preparing the Apple Watch connection…") }
            return reason
        case .actionRequired(let message):
            if watchStartInProgress { return String(localized: "Preparing the Apple Watch connection…") }
            return message
        }
    }

    var watchConnectionInProgress: Bool {
        watchStartInProgress
    }

    /// Activates the WCSession and caches `isWatchAppInstalled`. Called once from
    /// `CadenceApp.task{}` so it doesn't block launch (FR-8 reliability fix).
    func activateWCSession() {
        guard Self.liveWatchHREnabled, WCSession.isSupported() else { return }
        let session = WCSession.default
        // WatchConnectivity invokes its delegate on a private queue. Keep the
        // Objective-C delegate nonisolated and hop into AppModel's main actor.
        session.delegate = watchSessionDelegate
        session.activate()
    }

    #if DEBUG
    var watchSessionDelegateForTesting: any WCSessionDelegate { watchSessionDelegate }
    #endif

    private var _settings: AppSettings?
    private var _modelContainer: ModelContainer?
    private var _active: ActiveWorkoutModel?
    /// Original measurement time of the newest Watch HR reading seen.
    private(set) var watchLastSampleEnd: Date?
    /// Watch request → phone strength session it was started for.
    private var watchRequestSessionIDs: [UUID: UUID] = [:]
    /// Legacy Watch Today-plan cache retained only for migration/tests. New
    /// builds do not populate it from the Home coach pipeline.
    private var cachedTodayPlan: WatchSync.TodayPlan?
    private var cachedWeekSummary: WatchSync.WeekSummary?
    /// The exact shared Coach snapshot envelope last published by Home; separate from `cachedTodayPlan`.
    private(set) var cachedCoachSuggestionSnapshot: WatchCoachSuggestionEnvelope?
    /// The cardio suggestion envelope last published by Home's explicit "Suggest cardio".
    private(set) var cachedCardioSuggestionSnapshot: WatchCardioSuggestionEnvelope?
    /// Last 12-week mirror revision the Watch successfully accepted, plus any
    /// file transfers currently in flight. The mirror itself is a file transfer.
    private var cachedMesocycleMirrorRevision: String?
    private var inFlightMesocycleRevisions: Set<String> = []
    /// Workouts the user chose to send to the Watch; mirrored in the application context.
    private var cachedSentWorkouts: [WatchSync.TodayPlan.Session] = []
    private var watchPayloadTask: Task<Void, Never>?
    /// Last cardio history snapshot published to the Watch (tombstones included until the next
    /// content change); nil until built. Drives fingerprint-based no-resend.
    private var cachedCardioHistory: WatchSync.CardioHistorySnapshot?
    private var cardioHistoryPublishTask: Task<Void, Never>?
    private var cardioHistorySaveObserver: NSObjectProtocol?
    private var historyInvalidationObserver: NSObjectProtocol?

    private struct WatchPayloadSnapshot: Sendable {
        let customExercises: [WatchSync.CustomExercise]
        let customRoutines: [WatchSync.CustomRoutine]
        let recentPartnerNames: [String]
        let cardioHistory: WatchSync.CardioHistorySnapshot?
        let setDefaultSnapshot: WatchSetDefaultSnapshot?
        let mesocycleMirror: WatchMesocycleMirror?
        var cardioIntensityProfile: CardioIntensityProfile?
    }

    /// Last phone-resolved HRR profile sent to the Watch; the timestamp is kept while content is unchanged.
    private var cachedCardioIntensityProfile: CardioIntensityProfile?

    /// Last Health-derived inputs (resting HR, VO2max) for the shared phone profile. Every
    /// strength finalization path reads this without waiting on HealthKit.
    private var intensityHealthSnapshot: (restingHR: Double?, vo2Max: Double?)?

    /// Non-blocking shared profile: last valid Health snapshot plus the current max-HR
    /// override/age; falls back to the percent-max profile when no snapshot exists.
    func currentIntensityProfile() -> CardioIntensityProfile {
        CardioIntensityProfile.resolved(
            restingHR: intensityHealthSnapshot?.restingHR,
            userEnteredMaximumHR: _settings?.cardioMaximumHROverride,
            age: _settings?.userAge, vo2Max: intensityHealthSnapshot?.vo2Max,
            updatedAt: Date())
    }

    /// Reads Health and refreshes the snapshot; used ahead of time and by phone-origin paths.
    func refreshIntensityProfile(settings: AppSettings) async -> CardioIntensityProfile {
        let passive = await health.passiveReadinessSamples(days: 30)
        let vo2Max = await health.latestVO2Max()
        let resting = CardioIntensityProfileProvider.restingHR(from: passive)
        if resting != nil || vo2Max != nil { intensityHealthSnapshot = (resting, vo2Max) }
        return CardioIntensityProfileProvider.profile(
            samples: passive, vo2Max: vo2Max,
            maximumHROverride: settings.cardioMaximumHROverride,
            age: settings.userAge, updatedAt: Date())
    }

    /// Last default snapshot published; reused when a rebuild has identical content so the
    /// `generatedAt` stamp alone never churns the handshake revision.
    private var cachedSetDefaultSnapshot: WatchSetDefaultSnapshot?

    /// WCSession and its property-list dictionary are Foundation reference
    /// values, but the serialized queue is the sole owner of this handoff.
    /// Keeping the unchecked boundary here avoids pushing non-Sendable SDK
    /// types back onto the main actor just to perform the IPC write.
    private struct WatchContextWrite: @unchecked Sendable {
        let session: WCSession
        let context: [String: Any]
    }

    #if DEBUG
    var cachedTodayPlanForTesting: WatchSync.TodayPlan? { cachedTodayPlan }
    var cachedWeekSummaryForTesting: WatchSync.WeekSummary? { cachedWeekSummary }
    #endif

    func configureWatchSync(settings: AppSettings, container: ModelContainer,
                            active: ActiveWorkoutModel? = nil) {
        _settings = settings
        _modelContainer = container
        _active = active
        if applicationIsActive {
            // The first activation can precede container setup; catch up now.
            startHealthWorkoutObservation()
            Task { @MainActor in await requestCardioImport(.foreground) }
        }
        if historyInvalidationObserver == nil {
            // Any phone-side history change makes the published Coach snapshot stale.
            historyInvalidationObserver = NotificationCenter.default.addObserver(
                forName: .workoutHistoryChanged, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.invalidateWatchCoachSuggestion()
                        self?.scheduleWatchCardioHistoryPublish()
                        // Coalesced by the tracker; fingerprints keep unchanged history a no-op.
                        self?.pushSettingsContext(reason: .contentChanged)
                    }
                }
        }
        if cardioHistorySaveObserver == nil {
            // Cardio imports, upserts, deletes, restores and normal saves all commit through a
            // ModelContext save; the debounce and the fingerprint keep this cheap.
            cardioHistorySaveObserver = NotificationCenter.default.addObserver(
                forName: ModelContext.didSave, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        // Strength set saves are not cardio history: skip the
                        // debounced history scan while a strength workout is
                        // live. Completion posts .workoutHistoryChanged, which
                        // publishes the final cardio history.
                        guard self._active?.isActive != true else { return }
                        self.scheduleWatchCardioHistoryPublish()
                    }
                }
        }
        drainPendingWatchImportsIfNeeded()
    }

    // MARK: HealthKit cardio import (FR-2.1)

    /// The one serial owner of the Health cardio import. Foreground, authorization,
    /// observer, Home and retry triggers all route through it, so only a single
    /// ordered fetch → persist → commit-anchor operation is ever in flight.
    @ObservationIgnored private var cardioImporter: CardioImportCoordinator?

    private func cardioImportCoordinator() -> CardioImportCoordinator? {
        if let cardioImporter { return cardioImporter }
        guard let container = _modelContainer else { return nil }
        let coordinator = CardioImportCoordinator(
            provider: health,
            persist: { [weak self] delta in
                // Resolve the immutable profile on the main actor; Core never sees settings/HealthKit.
                let profile: CardioIntensityProfile?
                if let self, let settings = self._settings { profile = await self.refreshIntensityProfile(settings: settings) } else { profile = nil }
                return try await Task.detached(priority: .utility) {
                    try WorkoutRepository.applyCardioImport(
                        upserts: delta.upserts, deletedIDs: delta.deletedHealthKitUUIDs,
                        intensityProfile: profile,
                        in: ModelContext(container))
                }.value
            },
            onState: { [weak self] state in self?.applyCardioImportState(state) },
            onCommittedChange: { _ in
                // Post-commit only: Home/coach refresh and the Watch history publish.
                NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
            })
        cardioImporter = coordinator
        return coordinator
    }

    private func applyCardioImportState(_ state: CardioImportState) {
        switch state {
        case .idle: healthSyncStatus = .idle
        case .syncing: healthSyncStatus = .syncing
        case .completed(let at, let report):
            lastHealthCheckedAt = at
            healthSyncStatus = .completed(at, insertedCount: report.inserted)
        case .failed(let message): healthSyncStatus = .failed(message)
        case .unavailable:
            healthSyncStatus = .failed(String(localized: "Apple Health isn’t available on this device."))
        }
    }

    /// Requests an import from any trigger. Never prompts for authorization.
    func requestCardioImport(_ trigger: CardioImportTrigger) async {
        guard let coordinator = cardioImportCoordinator() else { return }
        await coordinator.request(trigger)
    }

    /// Installs the workout observer once; deliveries run the import without Home.
    func startHealthWorkoutObservation() {
        health.startWorkoutObservation { [weak self] completion in
            guard let self, let coordinator = self.cardioImportCoordinator() else {
                completion.finish()
                return
            }
            Task { @MainActor in await coordinator.handleObserverDelivery(completion) }
        }
    }

    func setApplicationActive(_ active: Bool) {
        applicationIsActive = active
        if active {
            startHealthWorkoutObservation()
            Task { @MainActor in await requestCardioImport(.foreground) }
            drainPendingWatchImportsIfNeeded()
            startWatchReconcileLoop()
        } else {
            watchReconcileTask?.cancel()
            watchReconcileTask = nil
        }
    }

    /// Foreground-only conservative cadence: a cheap local check every 30 s that only writes
    /// when the tracker's documented bounds allow it (confirmation older than 5 minutes, or an
    /// unacknowledged snapshot past its backoff). It also refreshes the time-derived status.
    private func startWatchReconcileLoop() {
        guard watchReconcileTask == nil else { return }
        watchReconcileTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled, let self else { return }
                self.refreshWatchSyncState()
                self.pushSettingsContext(reason: .periodic)
            }
        }
    }

    private func refreshWatchSyncState() {
        let activated = wcSession?.activationState == .activated
        let state = watchSyncTracker.state(installed: watchAppInstalled, activated: activated)
        if state != watchSyncState { watchSyncState = state }
    }

    /// Starts a (coalesced, acknowledged) settings reconciliation. `force` is the manual
    /// "Sync now": it always produces a fresh revision but never reports success itself.
    func pushSettingsContext(force: Bool = false, reason: WatchSyncTrigger = .contentChanged) {
        let trigger: WatchSyncTrigger = force && reason == .contentChanged ? .manual : reason
        guard let settings = _settings else {
            if force { watchSyncTracker.markSettingsUnavailable() }
            refreshWatchSyncState()
            return
        }
        guard let session = wcSession, session.isWatchAppInstalled else {
            // No Watch app: never write indefinitely.
            refreshWatchSyncState()
            return
        }
        guard watchSyncTracker.mayReconcile(trigger) else {
            Self.watchSyncLog.debug("coalesced trigger=\(trigger.rawValue, privacy: .public)")
            refreshWatchSyncState()
            return
        }
        let now = Date()
        let basePreferences = WatchSync.Preferences(
            unit: settings.unit,
            intervalColorBlind: settings.intervalColorBlind,
            restSeconds: settings.restSeconds,
            warmupMinutes: settings.warmupMinutes,
            cooldownMinutes: settings.cooldownMinutes,
            workoutSounds: settings.workoutSounds,
            spokenCues: settings.spokenCues,
            showStrengthEffort: settings.showStrengthEffort,
            recentPartnerNames: [],
            intervalProtocolID: settings.lastIntervalProtocolID
        )
        let container = _modelContainer
        let activeSessionID = _active?.strengthSession?.id
        let previousCardioIDs = Set(cachedCardioHistory?.liveItems.map(\.id) ?? [])
        let hrMaxOverride = settings.cardioMaximumHROverride
        let hrAge = settings.userAge
        watchPayloadTask?.cancel()
        watchPayloadTask = Task { [weak self] in
            // Resolved on the phone (never on the Watch) before the context is built.
            let resolvedProfile: CardioIntensityProfile?
            if let health = self?.health {
                let passive = await health.passiveReadinessSamples(days: 30)
                let vo2 = await health.latestVO2Max()
                resolvedProfile = CardioIntensityProfileProvider.profile(
                    samples: passive, vo2Max: vo2, maximumHROverride: hrMaxOverride,
                    age: hrAge, updatedAt: now)
                let resting = CardioIntensityProfileProvider.restingHR(from: passive)
                if resting != nil || vo2 != nil { self?.intensityHealthSnapshot = (resting, vo2) }
            } else { resolvedProfile = nil }
            let signpostID = OSSignpostID(log: Self.performanceLog)
            os_signpost(.begin, log: Self.performanceLog, name: "watchPayloadBuild", signpostID: signpostID)
            let basePayload = await Task.detached(priority: .utility) {
                guard let container else {
                    return WatchPayloadSnapshot(customExercises: [], customRoutines: [],
                                               recentPartnerNames: [], cardioHistory: nil,
                                               setDefaultSnapshot: nil, mesocycleMirror: nil)
                }
                let context = ModelContext(container)
                // AppSettings is main-actor-owned and not Sendable; a fresh instance reads the
                // same persisted UserDefaults, so the detached build never shares the live object.
                let exercises = (try? WorkoutRepository.allExercises(context)) ?? []
                // The Watch mirrors the phone's training-partner roster so its
                // Partners screen can show the same names with checkmarks.
                let peopleDescriptor = FetchDescriptor<Person>(
                    sortBy: [SortDescriptor(\Person.name)])
                let people = (try? context.fetch(peopleDescriptor)) ?? []
                let names = people
                    .filter { !$0.isMe && !$0.isArchived
                        && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    .map(\.name)
                let routineDescriptor = FetchDescriptor<CustomRoutine>(
                    predicate: #Predicate { $0.deletedAt == nil },
                    sortBy: [SortDescriptor(\CustomRoutine.name), SortDescriptor(\CustomRoutine.createdAt)])
                let routines = ((try? context.fetch(routineDescriptor)) ?? []).map { routine in
                    WatchSync.CustomRoutine(
                        id: routine.id,
                        name: routine.name,
                        exerciseCount: routine.exerciseCount,
                        payloadData: routine.payloadData,
                        payloadVersion: routine.payloadVersion,
                        updatedAt: routine.updatedAt)
                }
                return WatchPayloadSnapshot(
                    customExercises: exercises.filter(\.isCustom).map(WatchSync.CustomExercise.init),
                    customRoutines: routines,
                    recentPartnerNames: names,
                    cardioHistory: Self.buildCardioHistory(container: container, previous: previousCardioIDs, now: now),
                    setDefaultSnapshot: try? WatchSetDefaultSnapshotBuilder.make(context: context, now: now),
                    mesocycleMirror: try? WatchMesocycleMirrorBuilder.make(
                        context: context, settings: AppSettings(), now: now,
                        activeSessionID: activeSessionID))
            }.value
            os_signpost(.end, log: Self.performanceLog, name: "watchPayloadBuild", signpostID: signpostID)
            guard !Task.isCancelled else { return }
            var withProfile = basePayload
            withProfile.cardioIntensityProfile = resolvedProfile
            let payload = withProfile
            await MainActor.run {
                guard let self else { return }
                self.finishWatchSettingsContext(basePreferences: basePreferences,
                                                payload: payload, at: now,
                                                trigger: trigger, session: session)
            }
        }
    }

    private func finishWatchSettingsContext(basePreferences: WatchSync.Preferences,
                                            payload: WatchPayloadSnapshot,
                                            at date: Date,
                                            trigger: WatchSyncTrigger,
                                            session: WCSession) {
        var prefs = basePreferences
        prefs.recentPartnerNames = payload.recentPartnerNames
        if let fresh = payload.cardioIntensityProfile, CardioIntensityProfileProvider.isValid(fresh),
           !CardioIntensityProfileProvider.sameContent(fresh, cachedCardioIntensityProfile) {
            cachedCardioIntensityProfile = fresh
        } else if let rejected = payload.cardioIntensityProfile,
                  !CardioIntensityProfileProvider.isValid(rejected) {
            cachedCardioIntensityProfile = nil
        }
        prefs.cardioIntensityProfile = cachedCardioIntensityProfile
        var context = WatchSync.Preferences.contextDict(prefs, updatedAt: date)
        context[WatchSync.Key.customExercises] = payload.customExercises.map(\.propertyList)
        context[WatchSync.Key.customRoutines] = payload.customRoutines.map(\.propertyList)
        if let fresh = payload.setDefaultSnapshot {
            if let cached = cachedSetDefaultSnapshot,
               cached.version == fresh.version, cached.performers == fresh.performers {
                // Identical content: keep the old stamp so the fingerprint is unchanged.
            } else {
                cachedSetDefaultSnapshot = fresh
            }
        }
        if let snapshot = cachedSetDefaultSnapshot {
            context[WatchSync.Key.setDefaultSnapshot] = snapshot.propertyList
        }
        if let plan = cachedTodayPlan {
            context.merge(WatchSync.TodayPlan.contextDict(plan)) { _, new in new }
        } else {
            // A context is merged on the receiving side, so merely omitting the
            // keys would leave a stale plan visible on the Watch.
            context.removeValue(forKey: WatchSync.Key.todayPlanSessions)
            context.removeValue(forKey: WatchSync.Key.todayPlanUpdatedAt)
        }
        // The Watch generates personalized strength/cardio locally from the
        // 12-week mirror. No Coach/cardio suggestion snapshot is sent anymore.
        if let mirror = payload.mesocycleMirror,
           let revision = Self.mesocycleRevision(for: mirror) {
            context[WatchSync.Key.mesocycleMirrorRevision] = revision
            context[WatchSync.Key.mesocycleMirrorGeneratedAt] = mirror.generatedAt.timeIntervalSince1970
            sendMesocycleMirrorIfNeeded(mirror, revision: revision, session: session)
        }
        // The context is built fresh, so carry workouts sent to the Watch along with it.
        if !cachedSentWorkouts.isEmpty {
            context.merge(WatchSentWorkouts.contextDict(cachedSentWorkouts)) { _, new in new }
        }
        // The settings context is built fresh, so carry the This Week totals along with it.
        if let week = cachedWeekSummary {
            context.merge(WatchSync.WeekSummary.contextDict(week)) { _, new in new }
        }
        // Likewise the cardio history: omitting it would read as "older phone, keep cache" on the
        // Watch, so the freshly built (or still-cached) snapshot always rides along once known.
        if let fresh = payload.cardioHistory { adoptCardioHistory(fresh) }
        if let history = cachedCardioHistory {
            context.merge(history.contextDict) { _, new in new }
        }
        enqueueWatchContextWrite(context, on: session, at: date, trigger: trigger)
    }

    /// Stable content revision for the 12-week mirror. A changed history or
    /// settings value produces a new revision; an unchanged one skips the file
    /// transfer entirely.
    nonisolated private static func mesocycleRevision(for mirror: WatchMesocycleMirror) -> String? {
        guard let data = try? mirror.contentRevisionData() else { return nil }
        return WatchMesocycleHash.make(data)
    }

    private func sendMesocycleMirrorIfNeeded(_ mirror: WatchMesocycleMirror,
                                             revision: String,
                                             session: WCSession) {
        guard cachedMesocycleMirrorRevision != revision,
              !inFlightMesocycleRevisions.contains(revision) else { return }
        let envelope = WatchMesocycleEnvelope(revision: revision, mirror: mirror)
        guard let data = try? WatchMesocycleCodec.encode(envelope) else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("watch-mesocycle-\(revision).plist")
        do {
            try data.write(to: url, options: [.atomic])
        } catch {
            return
        }
        inFlightMesocycleRevisions.insert(revision)
        session.transferFile(url, metadata: [
            WatchMesocycleTransfer.revisionMetadataKey: revision,
            WatchMesocycleTransfer.generatedAtMetadataKey: mirror.generatedAt.timeIntervalSince1970
        ])
    }

    func mesocycleTransferFinished(revision: String?, success: Bool, fileURL: URL?) {
        if let revision { inFlightMesocycleRevisions.remove(revision) }
        if success, let revision { cachedMesocycleMirrorRevision = revision }
        if let fileURL { try? FileManager.default.removeItem(at: fileURL) }
    }

    nonisolated private static func buildCardioHistory(container: ModelContainer, previous: Set<UUID>,
                                                       now: Date) -> WatchSync.CardioHistorySnapshot {
        let context = ModelContext(container)
        let cutoff = now.addingTimeInterval(-Double(WatchSync.CardioHistorySnapshot.maxAgeDays + 1) * 86_400)
        let descriptor = FetchDescriptor<CardioWorkout>(predicate: #Predicate { $0.start >= cutoff })
        let rows = (try? context.fetch(descriptor)) ?? []
        return WatchCardioHistoryProjection.snapshot(from: rows, previousLiveIDs: previous, now: now)
    }

    /// Keeps the cached snapshot (and its tombstones) when the live rows are unchanged so an
    /// unchanged history keeps an identical fingerprint and is never resent. Returns whether it changed.
    @discardableResult
    private func adoptCardioHistory(_ fresh: WatchSync.CardioHistorySnapshot) -> Bool {
        if let cached = cachedCardioHistory, cached.liveItems == fresh.liveItems { return false }
        cachedCardioHistory = fresh
        return true
    }

    /// Debounced publisher for import/upsert/delete/restore and normal cardio save/delete commits.
    func scheduleWatchCardioHistoryPublish() {
        guard let container = _modelContainer, let session = wcSession, session.isWatchAppInstalled else { return }
        cardioHistoryPublishTask?.cancel()
        let previous = Set(cachedCardioHistory?.liveItems.map(\.id) ?? [])
        cardioHistoryPublishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            let now = Date()
            let fresh = await Task.detached(priority: .utility) {
                Self.buildCardioHistory(container: container, previous: previous, now: now)
            }.value
            guard !Task.isCancelled, let self else { return }
            guard self.adoptCardioHistory(fresh), let cached = self.cachedCardioHistory,
                  let session = self.wcSession, session.isWatchAppInstalled else { return }
            var context = session.applicationContext
            context.merge(cached.contextDict) { _, new in new }
            self.enqueueWatchContextWrite(context, on: session, at: now)
        }
    }

    /// The single choke point for phone→Watch context writes. It stamps a versioned envelope
    /// (or coalesces the write away), then records the write as *queued only*; confirmation
    /// comes exclusively from the Watch's acknowledgement.
    private func enqueueWatchContextWrite(_ context: [String: Any],
                                          on session: WCSession,
                                          at date: Date,
                                          trigger: WatchSyncTrigger = .contentChanged) {
        var stamped = WatchSyncHandshake.Envelope.stripping(context)
        let components = WatchSyncHandshake.Components(context: stamped)
        guard let envelope = watchSyncTracker.prepare(components: components, trigger: trigger) else {
            Self.watchSyncLog.debug("coalesced unchanged trigger=\(trigger.rawValue, privacy: .public)")
            refreshWatchSyncState()
            return
        }
        stamped.merge(envelope.contextEntries) { _, new in new }
        Self.watchSyncLog.info("snapshot queued trigger=\(trigger.rawValue, privacy: .public)")
        refreshWatchSyncState()
        let revision = envelope.revision
        let write = WatchContextWrite(session: session, context: stamped)
        Self.watchContextQueue.async { [weak self] in
            do {
                try write.session.updateApplicationContext(write.context)
                Task { @MainActor [weak self] in
                    self?.watchSyncTracker.markWritten(revision: revision)
                    self?.refreshWatchSyncState()
                }
            } catch {
                Task { @MainActor [weak self] in
                    Self.watchSyncLog.error("context write failed")
                    self?.watchSyncTracker.markWriteFailed(revision: revision)
                    self?.refreshWatchSyncState()
                }
            }
        }
    }

    /// Publishes today's coach suggestion so the Watch Today hero matches the phone.
    func updateWatchTodayPlan(_ plan: WatchSync.TodayPlan) {
        cachedTodayPlan = plan
        guard let session = wcSession, session.isWatchAppInstalled else { return }
        var context = session.applicationContext
        context.merge(WatchSync.TodayPlan.contextDict(plan)) { _, new in new }
        enqueueWatchContextWrite(context, on: session, at: plan.updatedAt)
    }

    /// Publishes the exact same-day Coach snapshot envelope Home built (never rebuilt during sync).
    func updateWatchCoachSuggestion(_ envelope: WatchCoachSuggestionEnvelope) {
        cachedCoachSuggestionSnapshot = envelope
        writeWatchCoachSuggestionContext(trigger: .contentChanged)
    }

    /// History/settings changed: drop the envelope and deliver the removal before any new one exists.
    func invalidateWatchCoachSuggestion() {
        guard cachedCoachSuggestionSnapshot != nil
                || (wcSession?.applicationContext[WatchSync.Key.coachSuggestionSnapshot] != nil) else { return }
        cachedCoachSuggestionSnapshot = nil
        writeWatchCoachSuggestionContext(trigger: .contentChanged)
    }

    private func writeWatchCoachSuggestionContext(trigger: WatchSyncTrigger) {
        guard let session = wcSession, session.isWatchAppInstalled else { return }
        var context = session.applicationContext
        context.removeValue(forKey: WatchSync.Key.coachSuggestionSnapshot)
        context.removeValue(forKey: WatchSync.Key.coachSuggestionSnapshotUpdatedAt)
        if let envelope = cachedCoachSuggestionSnapshot, let coach = try? WatchSync.contextDict(envelope) {
            context.merge(coach) { _, new in new }
        }
        enqueueWatchContextWrite(context, on: session, at: Date(), trigger: trigger)
    }

    /// Publishes the cardio suggestion the user explicitly generated on the phone.
    func updateWatchCardioSuggestion(_ envelope: WatchCardioSuggestionEnvelope) {
        cachedCardioSuggestionSnapshot = envelope
        writeWatchCardioSuggestionContext(trigger: .contentChanged)
    }

    /// Drops the cardio envelope and delivers the removal to the Watch.
    func invalidateWatchCardioSuggestion() {
        guard cachedCardioSuggestionSnapshot != nil
                || (wcSession?.applicationContext[WatchSync.Key.cardioSuggestionSnapshot] != nil) else { return }
        cachedCardioSuggestionSnapshot = nil
        writeWatchCardioSuggestionContext(trigger: .contentChanged)
    }

    private func writeWatchCardioSuggestionContext(trigger: WatchSyncTrigger) {
        guard let session = wcSession, session.isWatchAppInstalled else { return }
        var context = session.applicationContext
        context.removeValue(forKey: WatchSync.Key.cardioSuggestionSnapshot)
        context.removeValue(forKey: WatchSync.Key.cardioSuggestionSnapshotUpdatedAt)
        if let envelope = cachedCardioSuggestionSnapshot, let cardio = try? WatchSync.contextDict(envelope) {
            context.merge(cardio) { _, new in new }
        }
        enqueueWatchContextWrite(context, on: session, at: Date(), trigger: trigger)
    }

    /// "Send Workout to Watch": queues a designed workout on the Watch as "Sent from your phone".
    /// Returns false when no paired Watch app is reachable for delivery, so the UI can say so.
    @discardableResult
    func sendWorkoutToWatch(_ workout: WatchSync.TodayPlan.Session) -> Bool {
        guard let session = wcSession, session.isWatchAppInstalled else { return false }
        var context = session.applicationContext
        if cachedSentWorkouts.isEmpty {
            cachedSentWorkouts = WatchSentWorkouts.sessions(from: context)
        }
        cachedSentWorkouts = WatchSentWorkouts.adding(workout, to: cachedSentWorkouts)
        context.merge(WatchSentWorkouts.contextDict(cachedSentWorkouts)) { _, new in new }
        enqueueWatchContextWrite(context, on: session, at: Date())
        return true
    }

    /// Publishes this week's sets and cardio minutes for the Watch's This Week page. It merges into
    /// the application context and is skipped when unchanged, so Home refreshes don't re-send it.
    func updateWatchWeekSummary(_ summary: WatchSync.WeekSummary) {
        cachedWeekSummary = summary
        guard let session = wcSession, session.isWatchAppInstalled else { return }
        var context = session.applicationContext
        if let current = WatchSync.WeekSummary.from(context: context),
           current.sets == summary.sets, current.setsMinimum == summary.setsMinimum,
           current.setsTarget == summary.setsTarget, current.cardioMinutes == summary.cardioMinutes,
           current.cardioTargetMinutes == summary.cardioTargetMinutes,
           current.yogaMinutes == summary.yogaMinutes, current.yogaTargetMinutes == summary.yogaTargetMinutes {
            return
        }
        context.merge(WatchSync.WeekSummary.contextDict(summary)) { _, new in new }
        enqueueWatchContextWrite(context, on: session, at: summary.updatedAt)
    }

    /// Removes the retired weekly Today-plan projection from the Watch's
    /// application context. This is idempotent and safe during migration from
    /// older builds that still sent an automatic coach plan.
    func clearWatchTodayPlan() {
        cachedTodayPlan = nil
        watchPayloadTask?.cancel()
        guard let session = wcSession, session.isWatchAppInstalled else { return }
        var context = session.applicationContext
        context.removeValue(forKey: WatchSync.Key.todayPlanSessions)
        context.removeValue(forKey: WatchSync.Key.todayPlanUpdatedAt)
        enqueueWatchContextWrite(context, on: session, at: Date())
    }

    /// Tells the Apple Watch to start an `HKWorkoutSession` for the given
    /// exercise type and begin streaming live heart rate.
    func startWatchWorkout(type: CardioType) {
        startWatchWorkout(rawType: type.rawValue)
    }

    /// Starts a Watch workout for strength (maps to `.functionalStrengthTraining`).
    func startWatchStrength() {
        startWatchWorkout(rawType: "strength")
    }

    /// Tells the Apple Watch to start an `HKWorkoutSession` for the given
    /// raw type string and begin streaming live heart rate.
    func startWatchWorkout(rawType: String) {
        // Connect always does the right thing for the current state. It never
        // restarts a Watch that is connecting or live: that would close it.
        let belongs = currentPhoneWorkoutSessionID.map { watchHRConnection.isCapturing(sessionID: $0) } ?? true
        switch watchHRRelay.connectAction(requestedType: rawType, currentType: watchHRExpectedWorkoutType,
                                          belongsToWorkout: belongs) {
        case .wait: return
        case .repair where watchHRConnection.identity?.requestID == watchHRRelay.activeRequestID:
            repairWatchHR()
            return
        case .repair, .start: break
        }
        watchRetryArmed = false
        watchStartInProgress = true
        watchError = nil
        if WCSession.isSupported(), WCSession.default.activationState != .activated {
            pendingWatchStartType = rawType
            activateWCSession()
            return
        }
        performWatchStart(rawType: rawType, retryType: rawType, allowsRetry: true)
    }

    /// Connect on a link that was already requested but is quiet or timed out.
    private func repairWatchHR() {
        watchError = nil
        watchStartInProgress = true
        if watchHRRelay.freshBPM == nil { watchHRRelay.resumeConnecting() }
        armWatchTimeout()
        reconnectWatchHR()
    }

    private func armWatchTimeout() {
        watchTimeout?.invalidate()
        watchTimeout = Timer.scheduledTimer(
            withTimeInterval: 60,
            repeats: false,
            block: Self.watchTimeoutHandler(owner: self))
    }

    private func performWatchStart(rawType: String, retryType: String, allowsRetry: Bool) {
        watchStartInProgress = true
        guard watchAvailable, let session = wcSession else {
            watchStartInProgress = false
            watchError = String(localized: "Apple Watch is unavailable — install Cladiron on your Apple Watch and try again")
            return
        }
        watchError = nil
        watchTimeout?.invalidate()

        let requestID = UUID()
        // Bind this request to the concrete phone session now, so a delayed
        // message from workout A can never land in workout B.
        // Phone strength preflight starts before the WorkoutSession exists: use
        // the reserved identity the session will be created with.
        // Phone cardio also reserves up front: its PhoneLiveCardioSession is created later
        // (beginPhoneCardio) with this same ID so the mirrored channel routes from packet one.
        let reservation = currentPhoneWorkoutSessionID == nil ? reserveWatchPreflight() : nil
        let phoneSessionID = currentPhoneWorkoutSessionID ?? reservation?.phoneWorkoutSessionID
        // A start inside an already-running strength session has no reservation;
        // it still gets its own epoch so every envelope is identity-complete.
        let captureEpoch = reservation?.captureEpoch ?? UUID()
        if let phoneSessionID {
            watchRequestSessionIDs[requestID] = phoneSessionID
            WatchHeartRateRouteStore().add(sessionID: phoneSessionID, requestID: requestID, captureEpoch: captureEpoch)
        }
        pendingWatchStart = PendingWatchStart(requestID: requestID, retryType: retryType,
                                              allowsRetry: allowsRetry)
        let command = WatchHRCommand(action: .start, requestID: requestID,
                                     workoutType: rawType, issuedAt: nextWatchHRCommandIssuedAt(),
                                     phoneWorkoutSessionID: phoneSessionID,
                                     captureEpoch: phoneSessionID == nil ? nil : captureEpoch)
        // Durable, ordered copy first. When Cladiron isn't running on the
        // Watch, this is delivered as soon as the launch below brings it up,
        // and names the workout the launch started. The Watch treats the
        // immediate and queued copies as one command.
        lastWatchStartCommand = command
        watchHRExpectedWorkoutType = rawType
        if let phoneSessionID {
            watchLastSampleEnd = nil
            watchHRConnection.start(.init(phoneSessionID: phoneSessionID, requestID: requestID), now: Date())
            watchHRLog.info("command queued state=\(self.watchHRConnection.state.label, privacy: .public)")
            scheduleWatchReconcile()
        }
        session.transferUserInfo(command.payload)
        watchActive = false
        // Armed first so a launch that fails at once can cancel it.
        armWatchTimeout()
        if session.isReachable {
            watchHRRelay.begin(requestID: requestID)
            session.sendMessage(
                command.payload,
                replyHandler: Self.watchReplyHandler(owner: self, requestID: requestID),
                errorHandler: Self.watchErrorHandler(owner: self, requestID: requestID, rawType: rawType))
        } else {
            // Cladiron isn't running on the Watch. Open it rather than asking
            // the user to: HealthKit launches or wakes the Watch app and hands
            // it the workout, which it starts at once.
            watchHRRelay.begin(requestID: requestID, launchingWatchApp: true)
            launchWatchApp(rawType: rawType, requestID: requestID)
        }
    }

    nonisolated private static func watchReplyHandler(owner: AppModel, requestID: UUID) -> ([String: Any]) -> Void {
        { [weak owner] reply in
            let matchesRequest = (reply["requestID"] as? String).flatMap(UUID.init(uuidString:)) == requestID
            let accepted = reply["accepted"] as? Bool
            let reason = (reply["rejection"] as? String) ?? "unavailable"
            let rejection = WatchHRRejection(rawValue: reason)
            let activeRequestID = (reply["activeRequestID"] as? String).flatMap(UUID.init(uuidString:))
            Task { @MainActor [weak owner] in
                guard let owner, matchesRequest, let accepted else { return }
                owner.applyWatchStartReply(requestID: requestID, accepted: accepted,
                                           rejection: rejection, activeRequestID: activeRequestID)
            }
        }
    }

    /// Routes an answer to a start request. Only the first answer for the
    /// pending request acts; a duplicate acceptance just confirms.
    private func applyWatchStartReply(requestID: UUID, accepted: Bool,
                                      rejection: WatchHRRejection?, activeRequestID: UUID?) {
        guard requestID == watchHRRelay.activeRequestID else { return }
        if accepted, let sessionID = watchRequestSessionIDs[requestID],
           watchHRConnection.adopted(.init(phoneSessionID: sessionID, requestID: requestID)) {
            watchHRLog.info("adoption accepted")
        }
        guard let pending = pendingWatchStart, pending.requestID == requestID else {
            if accepted { watchHRRelay.acknowledged() }
            return
        }
        pendingWatchStart = nil
        if accepted { watchError = nil }
        handleWatchStartReply(accepted: accepted, rejection: rejection,
                              activeRequestID: activeRequestID,
                              retryType: pending.retryType, allowsRetry: pending.allowsRetry)
    }

    /// Reacts to a `start_workout` reply. A stale `.alreadyActive` rejection is
    /// the failure this phase fixes: tear the leaked watch session down and
    /// start once more with a fresh requestID after a short beat. Any other
    /// rejection — including a second `.alreadyActive` on the retry — surfaces
    /// the error text so the user sees a real message instead of a silent hang.
    private func handleWatchStartReply(accepted: Bool, rejection: WatchHRRejection?,
                                       activeRequestID: UUID?,
                                       retryType: String, allowsRetry: Bool) {
        if accepted {
            watchHRRelay.acknowledged()
            watchRetryArmed = false
            return
        }
        guard WatchHRRelay.shouldRetryAfterStop(rejection: rejection),
              let activeRequestID, allowsRetry, !watchRetryArmed else {
            watchStartInProgress = false
            watchTimeout?.invalidate(); watchTimeout = nil
            watchHRRelay.fail((rejection ?? .unavailable).userMessage)
            return
        }
        stopWatchWorkout(targetRequestID: activeRequestID)
        watchRetryArmed = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard let self, self.watchRetryArmed else { return }
            self.watchRetryArmed = false
            self.performWatchStart(rawType: retryType, retryType: retryType, allowsRetry: false)
        }
    }

    /// The immediate start message failed: the Watch app stopped being
    /// reachable (suspended, closed) between the check and the send. Open it
    /// instead; the queued copy of the command follows the launch.
    nonisolated private static func watchErrorHandler(owner: AppModel, requestID: UUID,
                                                      rawType: String) -> @Sendable (Error) -> Void {
        { [weak owner] _ in
            Task { @MainActor [weak owner] in
                owner?.watchStartMessageFailed(requestID: requestID, rawType: rawType)
            }
        }
    }

    private func watchStartMessageFailed(requestID: UUID, rawType: String) {
        guard watchHRRelay.activeRequestID == requestID,
              case .connecting = watchHRRelay.state else { return }
        watchHRRelay.begin(requestID: requestID, launchingWatchApp: true)
        launchWatchApp(rawType: rawType, requestID: requestID)
    }

    /// Opens Cladiron on the paired Watch with the workout
    /// (`CadenceWatchAppDelegate.handle(_:)` on the Watch starts it).
    private func launchWatchApp(rawType: String, requestID: UUID) {
        guard let provider = health as? HealthKitProvider else {
            watchAppLaunchFinished(requestID: requestID, launched: false, reason: nil)
            return
        }
        provider.startWatchApp(
            with: WatchWorkoutLaunch.configuration(forRawType: rawType),
            completion: Self.watchLaunchHandler(owner: self, requestID: requestID))
    }

    /// HealthKit calls this off the main thread; hop to the main actor.
    nonisolated private static func watchLaunchHandler(owner: AppModel,
                                                       requestID: UUID) -> @Sendable (Bool, (any Error)?) -> Void {
        { [weak owner] launched, error in
            let reason = error?.localizedDescription
            Task { @MainActor [weak owner] in
                owner?.watchAppLaunchFinished(requestID: requestID, launched: launched, reason: reason)
            }
        }
    }

    private func watchAppLaunchFinished(requestID: UUID, launched: Bool, reason: String?) {
        guard watchHRRelay.activeRequestID == requestID else { return }
        if launched {
            watchHRRelay.watchAppLaunched()
            return
        }
        // Withdraw the queued start so it can't begin a workout the next time
        // Cladiron opens on the Watch.
        stopWatchWorkout(targetRequestID: requestID)
        let detail = reason.map { " (\($0))" } ?? ""
        watchHRRelay.fail(String(localized: "Couldn’t open Cladiron on your Apple Watch\(detail). Check that it’s on your wrist and unlocked, then tap Connect."))
    }

    nonisolated private static func watchTimeoutHandler(owner: AppModel) -> @Sendable (Timer) -> Void {
        { [weak owner] _ in
            Task { @MainActor [weak owner] in
                guard let owner, owner.watchHRRelay.freshBPM == nil else { return }
                owner.watchHRRelay.timeout()
                owner.watchActive = false
                owner.watchStartInProgress = false
                owner.watchError = String(localized: "No heart rate arrived from your Apple Watch. Check that it’s on your wrist and unlocked, then tap Connect.")
                owner.watchTimeout?.invalidate()
            }
        }
    }

    // MARK: - Watch HR reconciliation

    /// The one status line under Connect: what is known right now.
    func watchHRKnownStatus(now: Date = Date()) -> String {
        if watchHRRelay.freshBPM(at: now) != nil { return String(localized: "Receiving live HR") }
        switch watchHRRelay.state {
        case .launchingWatchApp, .connecting, .waitingForSample, .timedOut, .failed:
            return watchConnectionStatus
        case .live, .actionRequired, .unavailable:
            if let watchError { return watchError }
            return watchStartInProgress ? watchConnectionStatus : watchHRStatusText
        }
    }

    /// Plain-language state for the live-workout HR row.
    var watchHRStatusText: String {
        switch watchHRConnection.state {
        case .notRequested, .ended, .ending: return String(localized: "Apple Watch HR is not connected")
        case .startingWatchWorkout: return String(localized: "Connecting to Watch")
        case .awaitingWatchAdoption, .awaitingFirstSample: return String(localized: "Watch workout started—waiting for HR")
        case .live:
            let now = Date()
            if watchHRConnection.isTransportLive(now: now) {
                return watchHRConnection.isSampleFresh(now: now)
                    ? String(localized: "Receiving live HR")
                    : String(localized: "Apple Watch connected — waiting for fresh heart rate")
            }
            return String(localized: "Apple Watch connection needs attention")
        case .reconciling: return String(localized: "Reconnecting")
        case .recoverableFailure(.watchOnlyWorkoutActive, _):
            return String(localized: "A workout is already running on your Apple Watch. End it there, then tap Connect.")
        case .recoverableFailure: return String(localized: "Connection needs attention")
        }
    }

    /// Runs the scoped repair protocol for the current request; it never starts
    /// a second Watch workout.
    func reconnectWatchHR() {
        guard let reason = watchHRConnection.userReconnect(now: Date()) else { return }
        sendWatchStateQuery(reason)
        scheduleWatchReconcile()
    }

    private func requestWatchReconcile(_ reason: WatchHRReconcileReason) {
        guard let reason = watchHRConnection.reachabilityOrActivation(reason, now: Date()) else { return }
        sendWatchStateQuery(reason)
        scheduleWatchReconcile()
    }

    /// Shared reconcile pass. The `Timer` below is suspended while the phone is
    /// locked, so background-delivered Watch packets (mirrored HR, heartbeats)
    /// also call this to catch overdue state queries and stale BPM.
    private func runWatchReconcileStep(now: Date) {
        let step = watchHRConnection.reconcileStep(now: now, externalBPMVisible: hrm.source == .appleWatch)
        if let reason = step.query { sendWatchStateQuery(reason) }
        // A stale external BPM must not stay visible to any consumer.
        if step.clearStaleBPM { hrm.clearExternalBPM() }
    }

    /// One-shot timer for the next bounded attempt; no continuous polling.
    private func scheduleWatchReconcile() {
        watchReconcileTimer?.invalidate()
        guard let delay = watchHRConnection.nextWakeDelay(now: Date()) else {
            watchReconcileTimer = nil
            return
        }
        watchReconcileTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.runWatchReconcileStep(now: Date())
                self.scheduleWatchReconcile()
            }
        }
    }

    private func sendWatchStateQuery(_ reason: WatchHRReconcileReason) {
        guard let identity = watchHRConnection.identity, let session = wcSession else { return }
        watchHRLog.info("state query reason=\(reason.rawValue, privacy: .public) attempt=\(self.watchHRConnection.attempts)")
        guard session.isReachable else {
            // Guaranteed delivery: redeliver the idempotent start; the Watch
            // treats a repeat of an adopted command as the same command.
            redeliverWatchStart()
            return
        }
        let query = WatchHRCommand(action: .query, requestID: identity.requestID,
                                   issuedAt: nextWatchHRCommandIssuedAt())
        session.sendMessage(query.payload,
                            replyHandler: Self.watchStateReplyHandler(owner: self, identity: identity),
                            errorHandler: Self.watchStateErrorHandler(owner: self))
    }

    /// WatchConnectivity invokes these on a background queue; closures formed
    /// inside a main-actor method inherit its isolation and trap there.
    nonisolated private static func watchStateReplyHandler(owner: AppModel,
                                                           identity: WatchHRConnectionIdentity) -> ([String: Any]) -> Void {
        { [weak owner] reply in
            let box = UncheckedWatchUserInfo(value: reply)
            Task { @MainActor [weak owner] in owner?.applyWatchStateReply(box.value, identity: identity) }
        }
    }

    nonisolated private static func watchStateErrorHandler(owner: AppModel) -> @Sendable (Error) -> Void {
        { [weak owner] _ in
            Task { @MainActor [weak owner] in owner?.redeliverWatchStart() }
        }
    }

    private func redeliverWatchStart() {
        guard var command = lastWatchStartCommand, let requestID = command.requestID,
              requestID == watchHRConnection.identity?.requestID, let session = wcSession else { return }
        let mayRestart = watchHRConnection.mayRestartWatchWorkout
        if mayRestart {
            command = command.reissued(at: nextWatchHRCommandIssuedAt())
            lastWatchStartCommand = command
        }
        // Only the newest copy waits in the queue.
        for transfer in session.outstandingUserInfoTransfers {
            let queued = WatchHRCommand(payload: transfer.userInfo)
            if queued?.action == .start, queued?.requestID == requestID { transfer.cancel() }
        }
        session.transferUserInfo(command.payload)
        if session.isReachable {
            session.sendMessage(command.payload,
                                replyHandler: Self.watchReplyHandler(owner: self, requestID: requestID),
                                errorHandler: nil)
        } else if mayRestart, let rawType = command.workoutType, let provider = health as? HealthKitProvider {
            // Not running or asleep: have HealthKit wake it, so the queued command
            // is handled now instead of whenever Cladiron next opens there.
            provider.startWatchApp(with: WatchWorkoutLaunch.configuration(forRawType: rawType),
                                   completion: Self.watchWakeHandler())
        }
    }

    /// Best effort; the timed retries and the 60 s timeout report failure.
    nonisolated private static func watchWakeHandler() -> @Sendable (Bool, (any Error)?) -> Void {
        { _, _ in }
    }

    private func applyWatchStateReply(_ reply: [String: Any], identity: WatchHRConnectionIdentity) {
        guard identity == watchHRConnection.identity, let report = WatchHRStateReport(payload: reply) else { return }
        let expectedType = watchHRExpectedWorkoutType ?? "strength"
        var decision = WatchHRConnection.decide(report: report, expecting: identity,
                                                expectedType: expectedType)
        if decision == .redeliverStart, !report.isWorkoutActive, !watchHRConnection.mayRestartWatchWorkout {
            // It was streaming and is gone: ended on the Watch. Connect restarts it.
            decision = .conflict(.watchNotRunningWorkout)
        }
        watchHRLog.info("reconcile decision applied")
        watchHRConnection.apply(decision)
        switch decision {
        case .accept:
            watchHRRelay.acknowledged()
        case .redeliverStart:
            redeliverWatchStart()
        case .stopOrphan(let orphan):
            // Only ever a phone-owned session (it carries a request ID); a
            // Watch-only workout reports no ID and is a conflict instead.
            // The same kind of workout is simply renamed by the new start.
            if report.workoutType == expectedType {
                redeliverWatchStart()
                return
            }
            let stop = WatchHRCommand(action: .stop, requestID: orphan, issuedAt: nextWatchHRCommandIssuedAt())
            wcSession?.sendMessage(stop.payload, replyHandler: nil, errorHandler: nil)
            wcSession?.transferUserInfo(stop.payload)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1.2))
                guard self?.watchHRConnection.identity == identity else { return }
                self?.redeliverWatchStart()
            }
        case .conflict:
            watchError = watchHRStatusText
        }
    }

    /// Tells the Apple Watch to end the `HKWorkoutSession` and stop streaming.
    func stopWatchWorkout() {
        let target = watchHRRelay.activeRequestID
            ?? currentPhoneWorkoutSessionID.flatMap { WatchHeartRateRouteStore().requestID(for: $0) }
        stopWatchWorkout(targetRequestID: target)
    }

    /// Phone-owned Watch stop scoped to the exact strength session. The
    /// durable route survives a phone relaunch, when the in-memory relay no
    /// longer remembers the request ID that started the Watch workout.
    func stopWatchWorkout(forPhoneSessionID sessionID: UUID) {
        // An old workout reaching its deadline must not stop the one under way.
        guard !watchHRConnection.isCapturing(otherThan: sessionID) else { return }
        let target = watchHRConnection.identity.flatMap {
            $0.phoneSessionID == sessionID ? $0.requestID : nil
        }
            ?? WatchHeartRateRouteStore().requestID(for: sessionID)
            ?? watchHRRelay.activeRequestID
        stopWatchWorkout(targetRequestID: target)
    }

    /// Sends both an immediate stop and an ordered, guaranteed-background copy.
    /// The request ID scopes a delayed copy to the session it was meant for.
    private func stopWatchWorkout(targetRequestID: UUID?) {
        watchRetryArmed = false
        watchLastSampleEnd = nil
        watchTimeout?.invalidate(); watchTimeout = nil
        watchReconcileTimer?.invalidate(); watchReconcileTimer = nil
        if watchHRConnection.identity?.requestID == targetRequestID { watchHRConnection.end() }
        watchHRRelay.cancel()
        watchActive = false
        watchStartInProgress = false
        watchError = nil
        hrm.clearExternalBPM()
        guard let targetRequestID else { return }
        requestWatchHeartRateFinalization(requestID: targetRequestID)
        let command = WatchHRCommand(action: .stop, requestID: targetRequestID,
                                     issuedAt: nextWatchHRCommandIssuedAt())
        guard let session = wcSession else {
            // Activation can still be in flight during launch/recovery. Queue
            // the durable command instead of dropping the Watch's only stop.
            pendingWatchStopCommands.append(command)
            if pendingWatchStopCommands.count > 8 { pendingWatchStopCommands.removeFirst() }
            return
        }
        deliverWatchStop(command, on: session)
    }

    /// Apple guarantees queued user-info delivery even if either app is
    /// suspended or temporarily unreachable. The matching request ID and
    /// command timestamp make the immediate/background duplicate harmless.
    private func deliverWatchStop(_ command: WatchHRCommand, on session: WCSession) {
        session.transferUserInfo(command.payload)
        if session.isReachable {
            session.sendMessage(command.payload, replyHandler: nil, errorHandler: nil)
        }
    }

    // MARK: - Durable Watch heart rate

    @ObservationIgnored private var _watchHeartRateReceiver: WatchHeartRateReceiver?
    private var watchHeartRateReceiver: WatchHeartRateReceiver {
        if let existing = _watchHeartRateReceiver { return existing }
        let receiver = makeWatchHeartRateReceiver()
        _watchHeartRateReceiver = receiver
        return receiver
    }

    private func makeWatchHeartRateReceiver() -> WatchHeartRateReceiver {
        let receiver = WatchHeartRateReceiver(
        store: WatchHeartRateReceiptDefaultsStore(),
        transport: PhoneWCHeartRateTransport(),
        finalizationStore: WatchHeartRateFinalizationDefaultsStore(),
        expectedRoute: { WatchHeartRateRouteStore().route(for: $0) },
        isTombstoned: { WatchHRTombstoneStore().tombstone(for: $0) != nil },
        persist: { [weak self] sessionID, observations in
            self?.persistWatchObservations(observations, sessionID: sessionID) ?? false
        })
        // Once, when the durable watermark is reached: refresh summary/History/This Week
        // (via the history-changed observers), the watch snapshot, and the Health backup.
        receiver.onFinalizationComplete = { [weak self] _ in
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
            self?.refreshWatchSyncState()
        }
        return receiver
    }

    /// Plain-language status while a finished workout awaits final Watch HR batches.
    func watchHRFinalizationStatusText(sessionID: UUID) -> String? {
        watchHeartRateReceiver.isReceivingRemainingMeasurements(sessionID: sessionID)
            ? "Receiving remaining Apple Watch measurements" : nil
    }

    /// Handles a versioned Watch HR protocol message. Returns the legacy
    /// `ack` flag; the protocol acknowledgement itself is sent by the receiver
    /// only after persistence succeeds.
    @discardableResult
    private func handleWatchHeartRateProtocol(_ message: [String: Any]) -> Bool {
        switch handleWatchHeartRateOutcome(message) {
        case .accepted, .duplicate, .tombstoned, .finalizationUpdated: return true
        case .rejected, .persistenceFailed: return false
        }
    }

    private func handleWatchHeartRateOutcome(_ message: [String: Any]) -> WatchHRReceiveOutcome {
        watchHeartRateReceiver.handle(message)
    }

    // MARK: Watch HR preflight reservation

    private static let preflightLedgerKey = "watchHR.preflightLedger.v1"

    var watchPreflightLedger: WatchHRPreflightLedger {
        get {
            UserDefaults.standard.data(forKey: Self.preflightLedgerKey)
                .flatMap { try? JSONDecoder().decode(WatchHRPreflightLedger.self, from: $0) } ?? WatchHRPreflightLedger()
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: Self.preflightLedgerKey) }
    }

    /// Reserved identity for the next phone-started strength workout. Persisted,
    /// stable across relaunch, and not a history workout.
    var watchPreflightReservation: WatchHRPreflightReservation? { watchPreflightLedger.reservation }

    @discardableResult
    func reserveWatchPreflight() -> WatchHRPreflightReservation {
        var ledger = watchPreflightLedger
        let before = ledger.reservation
        let reservation = ledger.reserve()
        watchPreflightLedger = ledger
        if let before, before.phoneWorkoutSessionID != reservation.phoneWorkoutSessionID {
            WatchHeartRateRouteStore().remove(sessionID: before.phoneWorkoutSessionID)
        }
        return reservation
    }

    /// The preflight was cancelled: tombstone the identity, drop buffered
    /// readings and its route so nothing can reach a later workout.
    func cancelWatchPreflight() {
        var ledger = watchPreflightLedger
        guard let cancelled = ledger.cancel() else { return }
        watchPreflightLedger = ledger
        // Persist the tombstone before the route disappears so delayed packets are ACKed, not replayed.
        if let route = WatchHeartRateRouteStore().routes.first(where: { $0.sessionID == cancelled }) {
            WatchHRTombstoneStore().add(WatchHRTombstone(sessionID: cancelled, requestID: route.requestID,
                                                         captureEpoch: route.captureEpoch))
        }
        WatchHeartRateRouteStore().remove(sessionID: cancelled)
        watchRequestSessionIDs = watchRequestSessionIDs.filter { $0.value != cancelled }
    }

    /// Binds the buffered preflight capture to the real session (created with
    /// the reserved ID) and records the readings inside its bounds.
    @discardableResult
    func adoptWatchPreflight(into session: WorkoutSession, now: Date = Date()) -> Bool {
        var ledger = watchPreflightLedger
        guard let adopted = ledger.adopt(sessionID: session.id, start: session.date, end: now) else { return false }
        watchPreflightLedger = ledger
        if !adopted.isEmpty { _ = persistWatchObservations(adopted, sessionID: session.id) }
        return true
    }

    /// Readings for a reserved ID with no WorkoutSession yet are kept durably;
    /// cancelled/adopted IDs are acknowledged and dropped.
    private func bufferPreAdoptionObservations(_ observations: [WatchHRObservation], sessionID: UUID) -> Bool {
        var ledger = watchPreflightLedger
        var accepted = true
        for o in observations {
            switch ledger.buffer(o, sessionID: sessionID) {
            case .buffered, .duplicate, .tombstoned: break
            case .unknown: accepted = false
            }
        }
        watchPreflightLedger = ledger
        return accepted
    }

    /// Writes observations through the session-owned recorder: the live one for
    /// the active workout, otherwise one bound to the retained finished session.
    private func persistWatchObservations(_ observations: [WatchHRObservation], sessionID: UUID) -> Bool {
        let make = { (source: HeartRateObservationSource, o: WatchHRObservation) in
            HeartRateObservation(source: source, observedAt: Date(timeIntervalSince1970: o.sampleEnd),
                                 bpm: o.bpm, sampleID: o.sampleID)
        }
        if let active = _active, let session = active.strengthSession, session.id == sessionID,
           let recorder = active.heartRateRecorder, recorder.sessionID == sessionID {
            for o in observations { recorder.record(make(o.source, o)) }
            // Durable Watch batches must be committed before the receiver ACKs
            // them; otherwise the outbox keeps retrying every 60 s and live HR
            // state never advances. Live bpm packets still use the recorder's
            // coalesced path, so only Watch-protocol batches force a flush.
            _ = recorder.flush()
            return !recorder.persistencePending && !recorder.hasUnflushedSamples
        }
        guard let container = _modelContainer else { return false }
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<WorkoutSession>(predicate: #Predicate { $0.id == sessionID })
        guard let session = try? context.fetch(descriptor).first else {
            return bufferPreAdoptionObservations(observations, sessionID: sessionID)
        }
        let recorder = PhoneStrengthHeartRateRecorder(session: session, save: { try context.save() })
        var accepted = 0
        for o in observations {
            if recorder.record(make(o.source, o)) == .accepted { accepted += 1 }
        }
        guard session.endedAt != nil else {
            return !recorder.persistencePending && !recorder.hasUnflushedSamples
        }
        if accepted == 0, !recorder.persistencePending, !session.intensitySummaryData.isEmpty {
            // Duplicate finalization replay for a session already persisted.
            return true
        }
        let profile = currentIntensityProfile()
        let saved = recorder.finalize(profile: profile)
        if saved { NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil) }
        return saved
    }

    /// Normal Finish: ask the Watch to flush instead of discarding. The route
    /// stays retained so a late batch merges into this exact session.
    private func requestWatchHeartRateFinalization(requestID: UUID) {
        let routes = WatchHeartRateRouteStore()
        guard let route = routes.routes.last(where: { $0.requestID == requestID }) else { return }
        let sessionID = route.sessionID
        routes.markFinalizationRequested(sessionID: sessionID)
        watchHeartRateReceiver.requestFinalization(sessionID: sessionID, watchRequestID: requestID,
                                                   captureEpoch: route.captureEpoch)
    }

    /// True while a finished workout still awaits the Watch's final heart-rate
    /// batches (`watchHRFinalizationPending`); its identifiers are retained.
    func watchHRFinalizationPending(sessionID: UUID) -> Bool {
        guard let route = WatchHeartRateRouteStore().routes.first(where: { $0.sessionID == sessionID }) else { return false }
        return route.finalizationRequested && !watchHeartRateReceiver.isFinalizationComplete(sessionID: sessionID)
    }

    /// Explicit, user-confirmed discard of a workout's retained Watch HR state.
    func discardWatchHeartRate(sessionID: UUID) {
        watchHeartRateReceiver.discard(sessionID: sessionID)
        WatchHeartRateRouteStore().remove(sessionID: sessionID)
    }

    private func nextWatchHRCommandIssuedAt(now: Date = Date()) -> TimeInterval {
        let next = WatchHRCommand.nextIssuedAt(now: now.timeIntervalSince1970,
                                               after: lastWatchHRCommandIssuedAt == 0 ? nil : lastWatchHRCommandIssuedAt)
        lastWatchHRCommandIssuedAt = next
        UserDefaults.standard.set(next, forKey: "watchHR.lastCommandIssuedAt")
        return next
    }

    var wcSession: WCSession? {
        guard WCSession.isSupported() else { return nil }
        let s = WCSession.default
        return s.activationState == .activated ? s : nil
    }

    private func recentPartnerNames() -> [String] {
        guard let container = _modelContainer else { return [] }
        let ctx = ModelContext(container)
        let descriptor = FetchDescriptor<Person>(sortBy: [SortDescriptor(\.name)])
        let people = (try? ctx.fetch(descriptor)) ?? []
        return people
            .filter { !$0.isMe && !$0.isArchived
                && !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map(\.name)
    }
}

// MARK: - Main-actor WatchConnectivity handlers

extension AppModel {
    fileprivate func watchActivationCompleted(installed: Bool) {
        watchAppInstalled = installed
        refreshWatchSyncState()
        pushSettingsContext(reason: .activation)
        if let session = wcSession, !pendingWatchStopCommands.isEmpty {
            let stops = pendingWatchStopCommands
            pendingWatchStopCommands.removeAll()
            for command in stops { deliverWatchStop(command, on: session) }
        }
        if installed, let rawType = pendingWatchStartType {
            pendingWatchStartType = nil
            performWatchStart(rawType: rawType, retryType: rawType, allowsRetry: true)
        }
    }

    /// The Watch asked for a snapshot (it saw missing/stale context): reconcile without user action.
    private func handleWatchSyncRequest(_ message: [String: Any]) {
        let outcome = watchSyncTracker.receiveWatchRequest(
            appliedRevision: message[WatchSyncHandshake.Key.appliedRevision] as? Int,
            protocolVersion: message[WatchSyncHandshake.Key.protocolVersion] as? Int)
        Self.watchSyncLog.info("watch request outcome=\(String(describing: outcome), privacy: .public)")
        refreshWatchSyncState()
        // Rebuild the Coach snapshot through Home's normal builder path (no fabricated workout).
        NotificationCenter.default.post(name: .watchCoachSuggestionRefreshRequested, object: nil)
        NotificationCenter.default.post(name: .cardioSuggestionRefreshRequested, object: nil)
        // An incompatible Watch keeps its current state; still offer the latest snapshot.
        pushSettingsContext(reason: .watchRequest)
    }

    /// Only a matching, valid acknowledgement confirms a snapshot.
    private func handleWatchSyncAck(_ ack: WatchSyncHandshake.Ack) {
        let outcome = watchSyncTracker.receive(ack: ack)
        Self.watchSyncLog.info("ack outcome=\(String(describing: outcome), privacy: .public)")
        refreshWatchSyncState()
        switch outcome {
        case .watchAhead, .watchBehind:
            pushSettingsContext(reason: .watchRequest)
        default:
            break
        }
    }

    fileprivate func watchStateChanged(installed: Bool) {
        let becameInstalled = installed && !watchAppInstalled
        watchAppInstalled = installed
        // Anything published while the Watch app was missing was dropped, so resend settings, the
        // Today plan and the This Week totals once it appears.
        refreshWatchSyncState()
        if becameInstalled { pushSettingsContext(reason: .installed) }
    }

    fileprivate func watchReachabilityChanged(reachable: Bool) {
        if reachable { pushSettingsContext(reason: .reachability) }
        if reachable {
            for route in WatchHeartRateRouteStore().routes where route.finalizationRequested
                && !watchHeartRateReceiver.isFinalizationComplete(sessionID: route.sessionID) {
                watchHeartRateReceiver.requestFinalization(sessionID: route.sessionID, watchRequestID: route.requestID,
                                                           captureEpoch: route.captureEpoch)
            }
        }
        guard reachable, watchHRRelay.activeRequestID != nil else { return }
        watchHRLog.info("reachability restored")
        requestWatchReconcile(.reachabilityChanged)
        // The Watch retries its latest sample after reachability returns. This
        // keeps a transient Apple Fitness/WatchConnectivity interruption from
        // becoming a permanent phone-side HR failure.
        watchError = nil
    }

    fileprivate func handleWatchMessage(_ message: [String: Any],
                                         replyHandler: (([String: Any]) -> Void)? = nil) {
        if WatchHRMessage.isWatchHRPayload(message) {
            let outcome = handleWatchHeartRateOutcome(message)
            let ack: Bool
            switch outcome {
            case .accepted, .duplicate, .tombstoned, .finalizationUpdated:
                ack = true
            case .rejected, .persistenceFailed:
                ack = false
            }
            if ack, case .success(let parsed) = WatchHRMessage.parse(message) {
                promoteDurableWatchHR(parsed, now: Date())
            }
            replyHandler?(["ack": ack])
            return
        }
        if let requestIDString = message["requestID"] as? String,
           let requestID = UUID(uuidString: requestIDString),
           let accepted = message["accepted"] as? Bool {
            // The Watch's answer to the queued copy of a start, sent as a
            // message. For a Watch app the phone launched it is the only
            // answer. The 60 s timeout keeps running until the first heart
            // rate, so an accepted start that never streams still reports.
            applyWatchStartReply(
                requestID: requestID,
                accepted: accepted,
                rejection: (message["rejection"] as? String).flatMap(WatchHRRejection.init(rawValue:)),
                activeRequestID: (message["activeRequestID"] as? String).flatMap(UUID.init(uuidString:)))
            replyHandler?(accepted ? ["ack": true] : ["ack": false])
            return
        }
        if message["action"] as? String == "mindfulness_completion" {
            guard applicationIsActive else {
                enqueuePendingWatchImport(message)
                replyHandler?(["ack": false])
                return
            }
            let accepted = handleWatchMindfulnessCompletion(message)
            replyHandler?(accepted ? mindfulnessCompletionAck(for: message) : ["ack": false])
            return
        }
        if message["action"] as? String == "cardio_completion" {
            guard applicationIsActive else {
                enqueuePendingWatchImport(message)
                replyHandler?(["ack": false])
                return
            }
            let accepted = handleWatchCardioCompletion(message)
            replyHandler?(accepted ? completionAck(for: message) : ["ack": false])
            return
        }
        if message[WatchSync.Key.command] as? String == WatchSync.Key.requestSettingsSync {
            handleWatchSyncRequest(message)
            replyHandler?(["ack": true])
            return
        }
        if let ack = WatchSyncHandshake.Ack(message: message) {
            handleWatchSyncAck(ack)
            replyHandler?(["ack": true])
            return
        }

        if let status = WatchHRLiveStatus(payload: message) {
            runWatchReconcileStep(now: Date())
            switch watchHRConnection.receiveTransportHeartbeat(requestID: status.requestID, at: Date()) {
            case .accepted:
                if let end = status.lastRealSampleEnd {
                    watchLastSampleEnd = max(watchLastSampleEnd ?? .distantPast, end)
                }
                // A transport heartbeat must not inject or revive a stale BPM.
                if !status.sensorHasFreshReading { hrm.clearExternalBPM() }
                scheduleWatchReconcile()
                replyHandler?(["ack": true])
            case .rejectedMismatch, .rejectedInactive:
                replyHandler?(["ack": false])
            }
            return
        }

        guard let bpm = message["bpm"] as? Double,
              let requestIDString = message["requestID"] as? String,
              let requestID = UUID(uuidString: requestIDString) else {
            replyHandler?(["ack": false])
            return
        }
        if let rejection = watchHRRelay.sampleRejection(requestID: requestID) {
            // Explicit negative status, never `ack: true`, so the Watch and the
            // user can see the sample was not applied.
            watchHRLog.notice("sample rejected reason=\(rejection, privacy: .public)")
            if rejection == "requestMismatch" { _ = watchHRConnection.receiveSample(requestID: requestID, at: Date()) }
            replyHandler?(["ack": false, "rejection": rejection])
            if rejection == "requestMismatch" { requestWatchReconcile(.requestMismatch) }
            return
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            if self.watchHRRelay.receive(bpm: Int(bpm), requestID: requestID) {
                _ = self.watchHRConnection.receiveSample(requestID: requestID, at: Date())
                self.scheduleWatchReconcile()
                self.watchTimeout?.invalidate(); self.watchTimeout = nil
                self.watchError = nil
                self.watchActive = true
                self.watchStartInProgress = false
                self.hrm.injectExternalBPM(bpm)
                self.recordWatchObservation(message, bpm: bpm, requestID: requestID)
            }
        }
        replyHandler?(["ack": true])
    }

    /// Captures a real, timestamped Watch reading into the active session's
    /// durable recorder. Packets without a measurement timestamp (display
    /// heartbeats from older Watch builds) are never recorded; a resent
    /// heartbeat reuses its `sampleEnd` and deduplicates.
    private func recordWatchObservation(_ message: [String: Any], bpm: Double, requestID: UUID) {
        if let end = message["sampleEnd"] as? TimeInterval {
            // Age is the measurement time, never the heartbeat receipt time.
            watchLastSampleEnd = max(watchLastSampleEnd ?? .distantPast, Date(timeIntervalSince1970: end))
        }
        guard let end = message["sampleEnd"] as? TimeInterval else { return }
        let source: HeartRateObservationSource = (message["source"] as? String)
            .flatMap(HeartRateObservationSource.init(rawValue:)) ?? .watchHealthKit
        recordWatchReading(bpm: bpm, at: Date(timeIntervalSince1970: end), source: source,
                           sampleID: message["sampleID"] as? String, requestID: requestID)
    }

    /// Every live route records here. The same reading can arrive by more than
    /// one route; the recorder keeps one per measurement time.
    private func recordWatchReading(bpm: Double, at end: Date, source: HeartRateObservationSource,
                                    sampleID: String?, requestID: UUID) {
        guard let session = _active?.strengthSession,
              (watchRequestSessionIDs[requestID]
                  ?? WatchHeartRateRouteStore().sessionID(for: requestID)) == session.id,
              let recorder = _active?.heartRateRecorder, recorder.sessionID == session.id else { return }
        recorder.record(HeartRateObservation(
            source: source, observedAt: end, bpm: bpm, requestID: requestID, sampleID: sampleID))
    }

    /// Identity of the live phone workout (strength or phone cardio) HR is scoped to.
    var currentPhoneWorkoutSessionID: UUID? {
        WatchHRMirrorRouting.activeSessionID(strength: _active?.strengthSession?.id, cardio: livePhoneCardioSessionID)
    }

    /// The phone cardio workout actually under way. A leftover record never counts.
    private var livePhoneCardioSessionID: UUID? {
        guard let cardio = phoneCardio.session else { return nil }
        return WatchHRMirrorRouting.ownedCardioSessionID(
            cardio.id, isFinished: cardio.receipt != nil,
            hasRecorder: phoneCardioContexts[cardio.id] != nil,
            isInUse: phoneCardioHasLiveView || parkedCardio.isParked || _active?.liveWorkout.active != nil)
    }

    /// Workout, or reserved preflight identity, that live Watch HR belongs to.
    private var liveWatchHRSessionID: UUID? {
        WatchHRMirrorRouting.liveSessionID(requested: watchHRConnection.identity?.phoneSessionID,
                                           workout: currentPhoneWorkoutSessionID)
    }

    /// Live HR from the mirrored workout session, the route that keeps working
    /// with the Watch screen dimmed. Scoped by session, request and capture
    /// epoch, shown and recorded; never touches the durable outbox.
    func handleMirroredHeartRate(_ chunks: [Data], now: Date = Date()) {
        // Packet arrival can wake a locked phone; use it to run overdue reconciliation.
        runWatchReconcileStep(now: now)
        for packet in WatchHRMirrorRouting.decode(chunks) {
            let decision = WatchHRMirrorRouting.decide(
                packet, activeSessionID: liveWatchHRSessionID,
                activeRequestID: watchHRConnection.identity?.requestID,
                routeCaptureEpoch: WatchHeartRateRouteStore().route(for: packet.phoneWorkoutSessionID)?.captureEpoch,
                now: now, staleAfter: WatchHRRelaySchedule.sensorQuietLimit)
            guard decision == .accept else { continue }
            let end = Date(timeIntervalSince1970: packet.sampleEnd)
            // An equal time is the Watch's heartbeat: same reading, link alive.
            guard end >= (watchLastSampleEnd ?? .distantPast) else { continue }
            watchLastSampleEnd = end
            guard watchHRRelay.receive(bpm: Int(packet.bpm.rounded()), requestID: packet.watchRequestID) else { continue }
            _ = watchHRConnection.receiveSample(requestID: packet.watchRequestID, at: now)
            watchTimeout?.invalidate(); watchTimeout = nil
            watchError = nil
            watchActive = true
            watchStartInProgress = false
            hrm.injectExternalBPM(packet.bpm)
            recordWatchReading(bpm: packet.bpm, at: end, source: .watchHealthKit, sampleID: nil,
                               requestID: packet.watchRequestID)
            scheduleWatchReconcile()
        }
    }

    /// Promotes a durably persisted, fresh, active-capture batch into the live HR state.
    func promoteDurableWatchHR(_ message: WatchHRMessage, now: Date) {
        guard let newest = WatchHRLivePromotion.newestFreshObservation(
            in: message,
            activeSessionID: liveWatchHRSessionID,
            activeRequestID: watchHRConnection.identity?.requestID,
            now: now, staleAfter: WatchHRRelaySchedule.sensorQuietLimit
        ) else { return }

        let observedAt = Date(timeIntervalSince1970: newest.sampleEnd)
        watchLastSampleEnd = max(watchLastSampleEnd ?? .distantPast, observedAt)
        guard watchHRRelay.receive(bpm: Int(newest.bpm.rounded()),
                                   requestID: message.watchRequestID) else { return }
        _ = watchHRConnection.receiveSample(requestID: message.watchRequestID, at: now)
        hrm.injectExternalBPM(newest.bpm)
        watchTimeout?.invalidate(); watchTimeout = nil
        watchActive = true
        watchStartInProgress = false
        watchError = nil
        scheduleWatchReconcile()
    }

    fileprivate func handleWatchUserInfo(_ userInfo: [String: Any]) {
        if WatchHRMessage.isWatchHRPayload(userInfo) {
            guard case let .success(message) = WatchHRMessage.parse(userInfo) else {
                _ = handleWatchHeartRateProtocol(userInfo)
                return
            }
            let outcome = handleWatchHeartRateOutcome(userInfo)
            switch outcome {
            case .accepted, .duplicate:
                break
            case .tombstoned, .finalizationUpdated, .rejected, .persistenceFailed:
                return
            }
            promoteDurableWatchHR(message, now: Date())
            return
        }
        if let ack = WatchSyncHandshake.Ack(message: userInfo) {
            handleWatchSyncAck(ack)
            return
        }
        if userInfo[WatchSync.Key.command] as? String == WatchSync.Key.requestSettingsSync {
            handleWatchSyncRequest(userInfo)
            return
        }
        guard let action = userInfo["action"] as? String else { return }
        guard ["cardio_completion", "mindfulness_completion", "log_set", "end_session", "discard_session",
               "delete_exercise", "delete_set", "update_set", "delete_history",
               "set_unit", "set_distance_unit"]
                .contains(action) else { return }
        guard applicationIsActive else {
            enqueuePendingWatchImport(userInfo)
            return
        }
        if !processWatchUserInfo(userInfo) {
            enqueuePendingWatchImport(userInfo)
        }
    }

    @discardableResult
    private func handleWatchCardioCompletion(_ info: [String: Any]) -> Bool {
        guard let data = info["payload"] as? Data,
              let completion = try? WatchCardioCompletion.decode(data),
              let container = _modelContainer else { return false }
        let ctx = ModelContext(container)
        do {
            let profile = currentIntensityProfile()
            _ = try WorkoutRepository.ingest(completion, profile: profile, in: ctx)
            attachPendingWatchRoutes()
            let linkedOccurrence = (try? WatchScheduledOccurrenceLinker.completeCardio(
                completion, in: ctx)) ?? false
            let ack: [String: Any] = ["action": "cardio_completion_ack", "id": completion.id.uuidString]
            if let session = wcSession {
                session.transferUserInfo(ack)
                if session.isReachable { session.sendMessage(ack, replyHandler: nil, errorHandler: nil) }
            }
            if linkedOccurrence, let scheduledWorkoutID = completion.scheduledWorkoutID {
                NotificationCenter.default.post(name: .scheduledWorkoutChanged,
                                                object: scheduledWorkoutID)
            }
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
            return true
        } catch {
            // Keep the watch payload queued; a later delivery can retry it.
            return false
        }
    }

    @discardableResult
    private func handleWatchMindfulnessCompletion(_ info: [String: Any]) -> Bool {
        guard let data = info["payload"] as? Data,
              let completion = try? WatchMindfulnessCompletion.decode(data),
              let container = _modelContainer else { return false }
        let ctx = ModelContext(container)
        do {
            _ = try MindfulnessSessionStore.saveIfAbsent(completion.makeSession(), in: ctx)
            let ack: [String: Any] = ["action": "mindfulness_completion_ack",
                                      "id": completion.id.uuidString]
            if let session = wcSession {
                session.transferUserInfo(ack)
                if session.isReachable { session.sendMessage(ack, replyHandler: nil, errorHandler: nil) }
            }
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
            return true
        } catch {
            // Keep the Watch payload queued; a later delivery can retry it.
            return false
        }
    }

    private func mindfulnessCompletionAck(for info: [String: Any]) -> [String: Any] {
        guard let data = info["payload"] as? Data,
              let completion = try? WatchMindfulnessCompletion.decode(data) else { return ["ack": false] }
        return ["ack": true, "action": "mindfulness_completion_ack", "id": completion.id.uuidString]
    }

    private func completionAck(for info: [String: Any]) -> [String: Any] {
        guard let data = info["payload"] as? Data,
              let completion = try? WatchCardioCompletion.decode(data) else { return ["ack": false] }
        return ["ack": true, "action": "cardio_completion_ack", "id": completion.id.uuidString]
    }

    /// A completion route is "known" only when it matches a transfer the phone itself issued
    /// for the active session (never trusted from the payload alone).
    private func acceptedWatchCompletionRoute(for info: [String: Any]) -> WatchStrengthCompletionRoute? {
        guard let activeID = _active?.strengthSession?.id else { return nil }
        let envelope = StrengthCompletionEnvelope(userInfo: info)
        guard envelope.sessionID == activeID, let route = envelope.route,
              WatchHeartRateRouteStore().route(for: activeID)?.captureEpoch == route.captureEpoch else { return nil }
        return route
    }

    @discardableResult
    private func handleWatchStrengthMutation(_ info: [String: Any]) -> Bool {
        guard let container = _modelContainer else { return false }
        let ctx = ModelContext(container)
        do {
            let action = try WatchStrengthSyncApplier.apply(
                userInfo: info,
                in: ctx,
                phoneActiveID: _active?.strengthSession?.id,
                acceptedWatchRoute: acceptedWatchCompletionRoute(for: info),
                intensityProfile: currentIntensityProfile()
            )
            guard action != .ignored else { return true }
            switch action {
            case .logSet:
                NotificationCenter.default.post(name: .watchSetLogged, object: nil)
            case .endSession:
                // Watch-started completion: resolve the transfer route to this session and
                // finalize only when the chunk watermark is reached.
                if let sessionID = (info["session_id"] as? String).flatMap(UUID.init(uuidString:)),
                   let transfer = (info[WatchStrengthCompletionKey.transferID] as? String).flatMap(UUID.init(uuidString:)),
                   let epoch = (info[WatchStrengthCompletionKey.captureEpoch] as? String).flatMap(UUID.init(uuidString:)),
                   let final = info[WatchStrengthCompletionKey.finalSequence] as? Int {
                    do {
                        try watchHeartRateReceiver.registerCompletionTransfer(
                            sessionID: sessionID, transferID: transfer, captureEpoch: epoch, finalSequence: final) {
                            WatchHeartRateRouteStore().add(sessionID: sessionID, requestID: $0.requestID, captureEpoch: $0.captureEpoch)
                        }
                    } catch { return false }
                }
                // Narrow ack carrying only the stable completion ID, mirroring
                // cardio_completion_ack, so the Watch can remove its matching
                // local overlay without a second weekly-total transport channel.
                if let id = (info[StrengthCompletionKey.completionID] as? String).flatMap(UUID.init(uuidString:)),
                   let session = wcSession {
                    let ack: [String: Any] = ["action": "strength_completion_ack", "id": id.uuidString]
                    session.transferUserInfo(ack)
                    if session.isReachable { session.sendMessage(ack, replyHandler: nil, errorHandler: nil) }
                }
                NotificationCenter.default.post(name: .watchSessionEnded, object: nil)
            default:
                break
            }
            if action == .logSet || action == .endSession || action == .discardSession {
                NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: nil)
            }
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
            return true
        } catch {
            return false
        }
    }

    private func processWatchUserInfo(_ info: [String: Any]) -> Bool {
        guard let action = info["action"] as? String else { return true }
        switch action {
        case "cardio_completion":
            return handleWatchCardioCompletion(info)
        case "mindfulness_completion":
            return handleWatchMindfulnessCompletion(info)
        case "log_set", "end_session", "discard_session", "delete_exercise",
             "delete_set", "update_set", "delete_history":
            return handleWatchStrengthMutation(info)
        case "set_unit":
            handleWatchSetUnit(info)
            return true
        case "set_distance_unit":
            handleWatchSetDistanceUnit(info)
            return true
        default:
            return true
        }
    }

    private func enqueuePendingWatchImport(_ info: [String: Any]) {
        guard PropertyListSerialization.propertyList(info, isValidFor: .binary) else { return }
        guard let data = try? PropertyListSerialization.data(fromPropertyList: info,
                                                              format: .binary,
                                                              options: 0) else { return }
        var pending = UserDefaults.standard.array(forKey: Self.pendingWatchImportKey) as? [Data] ?? []
        pending.append(data)
        UserDefaults.standard.set(pending, forKey: Self.pendingWatchImportKey)
    }

    private func drainPendingWatchImportsIfNeeded() {
        guard applicationIsActive, _modelContainer != nil else { return }
        var pending = UserDefaults.standard.array(forKey: Self.pendingWatchImportKey) as? [Data] ?? []
        while let data = pending.first,
              let info = try? PropertyListSerialization.propertyList(from: data,
                                                                       options: [],
                                                                       format: nil) as? [String: Any] {
            guard processWatchUserInfo(info) else { break }
            pending.removeFirst()
        }
        UserDefaults.standard.set(pending, forKey: Self.pendingWatchImportKey)
    }

    private func handleWatchSetUnit(_ info: [String: Any]) {
        guard let raw = info["value"] as? String,
              let unit = MeasurementUnitPreference(rawValue: raw) else { return }
        _settings?.unit = unit
    }

    private func handleWatchSetDistanceUnit(_ info: [String: Any]) {
        guard let raw = info["value"] as? String,
              let du = DistanceUnitPreference(rawValue: raw) else { return }
        _settings?.distanceUnit = du
    }
}

/// WatchConnectivity calls its delegate from private queues. This object must
/// remain nonisolated at the Objective-C boundary; every app-state mutation is
/// explicitly scheduled on AppModel's main actor.
private final class WatchSessionDelegateProxy: NSObject, WCSessionDelegate, @unchecked Sendable {
    weak var owner: AppModel?

    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        guard activationState == .activated else { return }
        let installed = session.isWatchAppInstalled
        Task { @MainActor [weak owner] in
            owner?.watchActivationCompleted(installed: installed)
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionWatchStateDidChange(_ session: WCSession) {
        let installed = session.isWatchAppInstalled
        Task { @MainActor [weak owner] in
            owner?.watchStateChanged(installed: installed)
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor [weak owner] in
            owner?.watchReachabilityChanged(reachable: reachable)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let payload = UncheckedWatchUserInfo(value: message)
        Task { @MainActor [weak owner] in
            owner?.handleWatchMessage(payload.value)
        }
    }

    func session(_ session: WCSession,
                 didReceiveMessage message: [String: Any],
                 replyHandler: @escaping ([String: Any]) -> Void) {
        let payload = UncheckedWatchUserInfo(value: message)
        let reply = UncheckedWatchReplyHandler(value: replyHandler)
        Task { @MainActor [weak owner] in
            owner?.handleWatchMessage(payload.value, replyHandler: reply.value)
        }
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        let payload = UncheckedWatchUserInfo(value: userInfo)
        Task { @MainActor [weak owner] in
            owner?.handleWatchUserInfo(payload.value)
        }
    }

    func session(_ session: WCSession, didReceive file: WCSessionFile) {
        if file.metadata?[WatchCardioCompletion.fileMetadataKey] != nil {
            // Read now: the system deletes the file when this returns.
            guard let payload = try? Data(contentsOf: file.fileURL) else { return }
            Task { @MainActor [weak owner] in
                owner?.handleWatchUserInfo(["action": "cardio_completion", "payload": payload])
            }
            return
        }
        guard let id = file.metadata?[WatchRouteFile.metadataKey] as? String else { return }
        // The system deletes the file when this returns, so it is kept here.
        guard AppModel.keepWatchRoute(at: file.fileURL) else { return }
        Task { @MainActor [weak owner] in
            owner?.attachPendingWatchRoutes()
            owner?.acknowledgeWatchRoute(id)
        }
    }

    func session(_ session: WCSession,
                 didFinish fileTransfer: WCSessionFileTransfer,
                 error: Error?) {
        let revision = fileTransfer.file.metadata?[WatchMesocycleTransfer.revisionMetadataKey] as? String
        let url = fileTransfer.file.fileURL
        Task { @MainActor [weak owner] in
            owner?.mesocycleTransferFinished(revision: revision, success: error == nil, fileURL: url)
        }
    }
}

/// `WCSessionDelegate` guarantees property-list payloads, but its Objective-C
/// API predates `Sendable`. This wrapper documents that framework guarantee so
/// the callback can hand the immutable dictionary to the main actor.
private struct UncheckedWatchUserInfo: @unchecked Sendable {
    let value: [String: Any]
}

private struct UncheckedWatchReplyHandler: @unchecked Sendable {
    let value: ([String: Any]) -> Void
}

// MARK: - Watch sync notifications

extension Notification.Name {
    static let watchSetLogged = Notification.Name("watch.setLogged")
    static let watchSessionEnded = Notification.Name("watch.sessionEnded")
}

extension Notification.Name {
    /// The Watch asked for a fresh snapshot: Home rebuilds the Coach snapshot via its normal builder.
    static let watchCoachSuggestionRefreshRequested = Notification.Name("cadence.watchCoachSuggestionRefreshRequested")
    /// The Watch asked for a fresh snapshot: Home regenerates the cardio suggestion.
    static let cardioSuggestionRefreshRequested = Notification.Name("cadence.cardioSuggestionRefreshRequested")
}
