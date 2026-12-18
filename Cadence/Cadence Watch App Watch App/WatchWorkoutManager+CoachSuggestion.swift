import Foundation
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchWorkoutManager {
    /// Loads the mirror revision off the main actor. Cold launch used to
    /// decode the whole plist-backed mirror synchronously before first paint.
    func loadMesocycleMirrorRevisionInBackground() {
        Task.detached(priority: .utility) { [weak self] in
            let revision = WatchMesocycleMirrorStore().currentRevision
            await MainActor.run { [weak self] in
                guard let self, self.mesocycleMirrorRevision == nil else { return }
                self.mesocycleMirrorRevision = revision
            }
        }
    }

    /// Applies a phone-transferred 12-week mirror off the main actor. Older or
    /// duplicate files are ignored by the store; a newer one refreshes the
    /// locally generated plan. The temporary transfer file is cleaned up here.
    func applyMesocycleMirrorFile(at url: URL) {
        Task.detached(priority: .userInitiated) { [weak self] in
            defer { try? FileManager.default.removeItem(at: url) }
            guard let data = try? Data(contentsOf: url) else { return }
            let store = WatchMesocycleMirrorStore()
            guard store.apply(data: data) else { return }
            let revision = store.currentRevision
            await MainActor.run { [weak self] in
                self?.mesocycleMirrorRevision = revision
            }
        }
    }

    /// A newer mirror may have been sent as a file transfer. If this context
    /// announces a revision we do not have, ask once for a resend after
    /// reading the stored mirror off the main actor.
    func requestMirrorIfRevisionMismatch(_ revision: String) {
        Task.detached(priority: .utility) { [weak self] in
            let stored = WatchMesocycleMirrorStore().currentRevision
            guard revision != stored else { return }
            await MainActor.run { [weak self] in
                guard let self, self.lastMesocycleMirrorSyncRequest != revision else { return }
                self.lastMesocycleMirrorSyncRequest = revision
                self.requestSettingsSync()
            }
        }
    }

    /// The envelope only if unexpired and well-formed right now; expired data is diagnostic only.
    var startableCoachSuggestion: WatchCoachSuggestionEnvelope? {
        coachSuggestionCoordinator.startable(now: coachClock())
    }

    /// Restores the durable envelope (offline relaunch) and watches for Watch-local history changes.
    func startCoachSuggestionLifecycle() {
        coachSuggestionEnvelope = coachSuggestionCoordinator.current
        coachHistoryState.invalidatedAt = coachSuggestionCoordinator.invalidatedAt
        localHistoryObserver = NotificationCenter.default.addObserver(
            forName: WatchLocalHistoryMutation.name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in self?.invalidateCoachSuggestionForLocalHistory() }
            }
    }

    /// Persists (or removes) the Coach snapshot before anything is acknowledged. A rejected payload or
    /// failed write keeps the prior envelope, withholds the ACK, and returns false.
    func applyCoachSuggestion(_ incoming: WatchSync.IncomingContext, isHandshake: Bool) -> Bool {
        let outcome = coachSuggestionCoordinator.apply(incoming.coachSuggestion, isHandshakeSnapshot: isHandshake)
        coachSuggestionEnvelope = coachSuggestionCoordinator.current
        guard outcome == .rejected else { return true }
        syncCommitCoordinator = WatchSyncCommitCoordinator(
            appliedRevision: Self.loadAppliedSyncRecord()?.revision ?? 0)
        recordPhoneSyncFailure(String(localized: "Couldn't save Coach suggestion. Retrying."))
        return false
    }

    /// A Watch-only strength change makes the stored snapshot stale: drop it now (works offline),
    /// then ask the phone for a fresh one opportunistically.
    func invalidateCoachSuggestionForLocalHistory() {
        let hadSnapshot = coachSuggestionEnvelope != nil
        let now = coachClock()
        coachSuggestionCoordinator.invalidate(now: now)
        coachHistoryState = WatchCoachHistoryState(invalidatedAt: now, generation: coachHistoryState.generation + 1)
        coachSuggestionEnvelope = nil
        // Per-set logging fires this too; only the first call after a snapshot needs a refresh.
        if hadSnapshot { requestSettingsSync() }
    }
}
