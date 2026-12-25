import Foundation
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Two ways a recorded workout could lose data: the app stopping mid-run, and a
/// Watch route arriving before or after its workout.
extension AppModel {
    static let cardioJournal = CardioJournalStore(directory: supportDirectory)
    nonisolated private static var supportDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }
    nonisolated private static var pendingRoutesDirectory: URL {
        supportDirectory.appendingPathComponent("pending-watch-routes", isDirectory: true)
    }

    // MARK: A phone workout in progress

    /// Writes the live phone workout to disk now and then. Called from ticks and
    /// from location updates, so it also works with the screen locked.
    func journalPhoneCardio(now: Date = Date()) {
        guard let session = phoneCardio.session, session.receipt == nil,
              now.timeIntervalSince(lastCardioJournalAt) >= CardioJournalStore.interval,
              let context = phoneCardioContexts[session.id], let recorder = context.recorder,
              recorder.isRecording else { return }
        lastCardioJournalAt = now
        var entry = recorder.journalEntry(sessionID: session.id, customTitle: context.customTitle,
                                          goalMeters: context.goalMeters, at: now)
        entry.multisport = context.multisport
        let store = Self.cardioJournal
        Task.detached(priority: .utility) { try? store.save(entry) }
    }

    func clearCardioJournal() {
        lastCardioJournalAt = Date()
        let store = Self.cardioJournal
        // After any write already on its way.
        Task.detached(priority: .utility) { store.clear() }
    }

    /// At launch: offers a workout the last run of the app never finished.
    func findInterruptedCardio() {
        guard interruptedCardio == nil, phoneCardioContexts.isEmpty else { return }
        guard let entry = Self.cardioJournal.load() else { return }
        guard entry.isWorthRecovering else { clearCardioJournal(); return }
        interruptedCardio = entry
    }

    func saveInterruptedCardio() async {
        guard let entry = interruptedCardio, let container = phoneCardioModelContainer else { return }
        interruptedCardio = nil
        phoneCardio.detachTerminalSession()
        let context = ModelContext(container)
        let id = entry.sessionID
        let existing = try? context.fetchCount(FetchDescriptor<CardioWorkout>(predicate: #Predicate { $0.id == id }))
        if existing == 0 {
            var summary = entry.summary
            let profile: CardioIntensityProfile
            if let settings = phoneCardioSettings {
                profile = await cardioIntensityProfile(model: self, settings: settings)
            } else {
                profile = .ageEstimated(age: 35)
            }
            summary.intensityProfile = profile
            summary.metEstimate = METEstimator.cardio(type: summary.type, duration: summary.movingSeconds)
            guard let saved = try? WorkoutRepository.saveRecordedCardio(
                summary, source: .iphone, healthKitWorkoutUUID: nil, in: context) else {
                // Keep the file: the next launch can try again.
                return
            }
            let report = await healthBackup.enqueueAndDrain(cardio: saved)
            if let hkID = report.savedObjectIDs[saved.id] {
                saved.healthKitWorkoutUUID = hkID
                try? context.save()
            }
            NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil)
        }
        clearCardioJournal()
    }

    func discardInterruptedCardio() {
        interruptedCardio = nil
        phoneCardio.detachTerminalSession()
        clearCardioJournal()
    }

    // MARK: Routes from the Watch

    /// Keeps the file first, so a route that beats its workout is not lost.
    nonisolated static func keepWatchRoute(at url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url), let file = try? WatchRouteFile.decode(data) else { return false }
        let directory = pendingRoutesDirectory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let target = directory.appendingPathComponent("\(file.workoutID.uuidString).plist")
        return (try? data.write(to: target, options: .atomic)) != nil
    }

    /// Joins every waiting route with its workout and tells the Watch.
    func attachPendingWatchRoutes() {
        guard let container = phoneCardioModelContainer else { return }
        let directory = Self.pendingRoutesDirectory
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        guard !urls.isEmpty else { return }
        let context = ModelContext(container)
        var attached = false
        for url in urls {
            guard let data = try? Data(contentsOf: url), let file = try? WatchRouteFile.decode(data) else {
                try? FileManager.default.removeItem(at: url)
                continue
            }
            guard let result = try? CardioRouteStore.attach(file, in: context), result != .workoutMissing else { continue }
            try? FileManager.default.removeItem(at: url)
            if result == .attached { attached = true }
        }
        if attached { NotificationCenter.default.post(name: .workoutHistoryChanged, object: nil) }
    }

    func acknowledgeWatchRoute(_ id: String) {
        wcSession?.transferUserInfo(["action": WatchRouteFile.acknowledgement, "id": id])
    }
}
