import Foundation
import WatchConnectivity
import CadenceCore

/// Durable Watch → iPhone handoff for completed mindfulness sessions. The
/// pending list survives relaunch; a session leaves the queue only after the
/// phone acknowledges that its local row was saved.
@MainActor
final class WatchMindfulnessSync {
    static let shared = WatchMindfulnessSync()

    private let pendingKey = "watch.pendingMindfulnessCompletions"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private init() {}

    func enqueue(_ completion: WatchMindfulnessCompletion) {
        var pending = load()
        pending.removeAll { $0.id == completion.id }
        pending.append(completion)
        save(pending)
        flush()
    }

    func acknowledge(_ id: UUID) {
        var pending = load()
        pending.removeAll { $0.id == id }
        save(pending)
    }

    func flush() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        for completion in load() {
            guard let data = try? completion.encoded() else { continue }
            session.transferUserInfo(["action": "mindfulness_completion", "payload": data])
        }
    }

    private func load() -> [WatchMindfulnessCompletion] {
        guard let data = UserDefaults.standard.data(forKey: pendingKey),
              let decoded = try? decoder.decode([WatchMindfulnessCompletion].self, from: data) else {
            return []
        }
        return decoded
    }

    private func save(_ pending: [WatchMindfulnessCompletion]) {
        guard let data = try? encoder.encode(pending) else { return }
        UserDefaults.standard.set(data, forKey: pendingKey)
    }
}
