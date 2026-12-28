import SwiftUI
import WatchKit
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import os.log

@main
@MainActor
struct CadenceWatchApp: App {
    let bootstrap: WatchStoreBootstrap

    /// Receives the workout the iPhone opens with `startWatchApp`, and owns the
    /// workout manager so that workout and the UI share one manager.
    @WKApplicationDelegateAdaptor(CadenceWatchAppDelegate.self) private var appDelegate
    private var watchManager: WatchWorkoutManager { appDelegate.watchManager }
    @State private var watchAppSettings: AppSettings = {
        let s = AppSettings()
        if s.unit == .kilograms {
            s.unit = WeightIncrement.unitDefault()
        }
        #if DEBUG
        // Miles in the US and UK pictures; a real Watch gets the unit from the iPhone.
        if WatchScreenshotSupport.isScreenshotLaunch, DistanceFormat.seedUnitIfNeeded() {
            s.distanceUnit = DistanceFormat.storedUnit()
        }
        #endif
        return s
    }()

    var body: some Scene {
        WindowGroup {
            if let container = bootstrap.container, !bootstrap.isRecovery {
                Group {
                    VStack(spacing: 0) {
                        if let message = bootstrap.recoveryMessage {
                            Label(message, systemImage: "externaldrive.badge.checkmark")
                                .watchCaption().foregroundStyle(.secondary)
                                .multilineTextAlignment(.center).padding(.horizontal, 8).padding(.top, 4)
                        }
                        WatchRootView()
                        }
                        .environment(watchManager)
                        .environment(watchAppSettings)
                        .onAppear { WatchCueAudioHub.shared.observeSettings(watchAppSettings) }
                        .task {
                            // HealthKit decides whether the Heart Rate Access
                            // boundary shows (it has never been asked for the
                            // types Cladiron needs), and whether the launcher's
                            // "Health access needed" row is still true.
                            await watchManager.refreshHealthAuthorizationState()
                        }
                        .task(id: watchManager.needsInitialHealthAuthorization) {
                            // The first frame is intentionally an explicit
                            // permission boundary. WatchConnectivity activation,
                            // recovery, settings application, and catalog work
                            // all wait until the user finishes that boundary.
                            guard !watchManager.needsInitialHealthAuthorization else { return }
                            await Task.yield()
                            watchManager.watchAppSettings = watchAppSettings
                            watchManager.strengthModelContainer = container
                            watchManager.reconcileWatchStrengthInactivity()
                            watchManager.reconcileCardioInactivity()
                            if !watchManager.launchSyncStarted {
                                watchManager.launchSyncStarted = true
                                watchManager.activateWCSession()
                                watchManager.recoverActiveWorkoutIfNeeded()
                            }
                            bootstrap.prepareCatalogIfNeeded()
                        }
                }
                .modelContainer(container)
            } else {
                WatchStoreRecoveryView(bootstrap: bootstrap, watchManager: watchManager)
            }
        }
    }

    init() {
        bootstrap = WatchStoreBootstrap()
    }
}

/// Nonfatal Watch-local store bootstrap. It quarantines only the three SwiftData
/// default-store files and leaves the app usable even when persistence is broken.
@MainActor
final class WatchStoreBootstrap: ObservableObject {
    typealias Policy = WatchStoreBootstrapPolicy<ModelContainer>
    @Published private(set) var result: Policy.Result = Policy.Result(container: nil, state: .idle)
    @Published private(set) var container: ModelContainer?
    private var retryInProgress = false
    private var catalogPreparationStarted = false
    private static let logger = Logger(subsystem: "com.cladiron.app", category: "WatchStoreBootstrap")

    var isRecovery: Bool {
        if result.state == .degraded { return true }
        return container == nil
    }

    var recoveryMessage: String? {
        guard result.state == .recovered else { return nil }
        let url = result.quarantinedAt ?? FileManager.default.temporaryDirectory
        return String(localized: "Previous Watch data was recovered to \(url.lastPathComponent).")
    }

    #if DEBUG
    /// Debug-only placeholder used by the Watch screenshot catalogue to render
    /// the recovery screen without touching the simulator's real store.
    init(catalogPlaceholder: Bool) {
        result = Policy.Result(container: nil, state: .degraded)
        container = nil
    }
    #endif

    init() {
        // Delegate the open/quarantine/retry/fall-back-to-memory
        // state machine entirely to the already-tested, generic policy.
        // `seed` is a deliberate no-op here — real users get data via
        // Local-only store, never cloud restore or starter-library seeding (mirrors the
        // iPhone app's CadenceApp.swift, which defers that same seed work so
        // a store open is never blocked by a cloud account).
        let policy = Policy(
            createPersistent: {
                try CadenceStore.makeModelContainer(inMemory: false, includesWatchCardioHistory: true)
            },
            createInMemory: {
                try CadenceStore.makeModelContainer(inMemory: true, includesWatchCardioHistory: true)
            },
            quarantine: { try Self.quarantineStore() },
            seed: { _ in }
        )
        let outcome = policy.open()
        container = outcome.container
        result = outcome
    }

    func retry() {
        guard !retryInProgress else { return }
        retryInProgress = true
        defer { retryInProgress = false }
        do {
            let fresh = try CadenceStore.makeModelContainer(inMemory: false, includesWatchCardioHistory: true)
            container = fresh
            catalogPreparationStarted = false
            result = Policy.Result(container: fresh, state: .ready)
        } catch {
            Self.logger.error("Store retry failed: \(error.localizedDescription, privacy: .public)")
            result = Policy.Result(container: container, state: .degraded)
        }
    }

    /// Seeds the Watch exercise catalog after the first frame. The old
    /// initializer performed this full SwiftData write synchronously, which
    /// made the Watch app appear frozen on cold launch.
    ///
    /// The full reconciliation (DB++ decode plus a ~900-row catalog comparison)
    /// runs only when the app build or the stored exercise rows changed since
    /// the last successful run; otherwise launch does two cheap queries.
    func prepareCatalogIfNeeded() {
        guard !catalogPreparationStarted, let container else {
            return
        }
        catalogPreparationStarted = true
        let revision = StarterLibraryReconciliation.revision()
        // Lowest priority: after an update this decodes the whole database, and on
        // the Watch's two cores anything higher makes buttons miss taps.
        Task.detached(priority: .background) {
            let context = ModelContext(container)
            _ = try? StarterLibraryReconciliation.reconcileIfStale(context, revision: revision)
        }
    }

    private static func quarantineStore() throws -> URL? {
        let fm = FileManager.default
        let support = try fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let names = WatchStoreFiles.exactNames
        let existing = names.map { support.appendingPathComponent($0) }.filter { fm.fileExists(atPath: $0.path) }
        guard !existing.isEmpty else { return nil }
        let recovery = WatchStoreFiles.recoveryDirectory(in: support)
        try fm.createDirectory(at: recovery, withIntermediateDirectories: false)
        for file in existing {
            try fm.moveItem(at: file, to: recovery.appendingPathComponent(file.lastPathComponent))
        }
        return recovery
    }
}


struct WatchStoreRecoveryView: View {
    @ObservedObject var bootstrap: WatchStoreBootstrap
    let watchManager: WatchWorkoutManager
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                WatchTitleSubtitleCard(
                    title: String(localized: "Check storage"),
                    subtitle: String(localized: "Phone data is safe"))
                    .accessibilityHint(Text("The Watch is using a temporary store until it can try again. Your iPhone data is unaffected."))
                Button {
                    WatchHaptics.tap()
                    bootstrap.retry()
                } label: {
                    Text("Try again")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watch.storeRecovery.retry")
                Button {
                    WatchHaptics.tap()
                    watchManager.requestSettingsSync()
                    bootstrap.retry()
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Sync from iPhone"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.storeRecovery.syncPhone")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(WatchTone.canvas.ignoresSafeArea())
            .watchScreenTitle("Storage", showsBack: false)
        }
        .accessibilityIdentifier("watch.storeRecovery")
    }
}
