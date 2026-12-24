import CadenceFeatures
import Foundation

/// Versioned phone-to-Watch control message for a live-HR workout session.
///
/// Stop commands are sent both interactively and through WatchConnectivity's
/// guaranteed background queue. `issuedAt` makes that duplicate idempotent and
/// prevents an old queued stop from ending a newer session.
public struct WatchHRCommand: Equatable, Sendable {
    public enum Action: String, Sendable { case start = "start_workout", stop = "stop_workout"
        /// Read-only state query; the Watch answers with a `WatchHRStateReport`.
        case query = "query_state"
    }

    public static let issuedAtKey = "watchHRCommandIssuedAt"

    public let action: Action
    public let requestID: UUID?
    public let workoutType: String?
    public let issuedAt: TimeInterval
    /// `WorkoutSession.id` of the phone-owned strength workout. Optional so
    /// older phones/Watches interoperate; durable HR delivery needs it.
    public let phoneWorkoutSessionID: UUID?
    /// Capture epoch of the reserved preflight this start belongs to.
    public let captureEpoch: UUID?

    public init(action: Action, requestID: UUID?, workoutType: String? = nil, issuedAt: TimeInterval,
                phoneWorkoutSessionID: UUID? = nil, captureEpoch: UUID? = nil) {
        self.captureEpoch = captureEpoch
        self.phoneWorkoutSessionID = phoneWorkoutSessionID
        self.action = action
        self.requestID = requestID
        self.workoutType = workoutType
        self.issuedAt = issuedAt
    }

    /// The same command, stamped again. The Watch ignores anything not newer
    /// than the last command it applied, so a repeat after a stop or a lost
    /// Watch workout needs a new time to count.
    public func reissued(at issuedAt: TimeInterval) -> WatchHRCommand {
        WatchHRCommand(action: action, requestID: requestID, workoutType: workoutType, issuedAt: issuedAt,
                       phoneWorkoutSessionID: phoneWorkoutSessionID, captureEpoch: captureEpoch)
    }

    public init?(payload: [String: Any]) {
        guard let rawAction = payload[WatchSync.Key.command] as? String,
              let action = Action(rawValue: rawAction),
              let issuedAt = payload[Self.issuedAtKey] as? Double else { return nil }
        let requestID = (payload["requestID"] as? String).flatMap(UUID.init(uuidString:))
        if action == .start, requestID == nil { return nil }
        self.init(action: action,
                  requestID: requestID,
                  workoutType: payload["type"] as? String,
                  issuedAt: issuedAt,
                  phoneWorkoutSessionID: (payload["phoneWorkoutSessionID"] as? String).flatMap(UUID.init(uuidString:)),
                  captureEpoch: (payload["captureEpoch"] as? String).flatMap(UUID.init(uuidString:)))
    }

    public var payload: [String: Any] {
        var result: [String: Any] = [
            WatchSync.Key.command: action.rawValue,
            Self.issuedAtKey: issuedAt,
        ]
        if let requestID { result["requestID"] = requestID.uuidString }
        if let workoutType { result["type"] = workoutType }
        if let phoneWorkoutSessionID { result["phoneWorkoutSessionID"] = phoneWorkoutSessionID.uuidString }
        if let captureEpoch { result["captureEpoch"] = captureEpoch.uuidString }
        return result
    }

    public func isNewer(than lastApplied: TimeInterval?) -> Bool {
        guard let lastApplied else { return true }
        return issuedAt > lastApplied
    }

    /// Produces a timestamp that remains strictly increasing even if several
    /// commands are emitted in one clock tick or the wall clock moves backward.
    public static func nextIssuedAt(now: TimeInterval, after previous: TimeInterval?) -> TimeInterval {
        guard let previous, now <= previous else { return now }
        return previous.nextUp
    }
}
