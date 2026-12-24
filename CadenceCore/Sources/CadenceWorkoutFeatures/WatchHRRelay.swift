import CadenceFeatures
import Foundation
import Observation

public enum WatchHRRejection: String, Codable, Sendable {
    case alreadyActive
    case watchWorkoutActive
    case unavailable
    case unsupported
    case healthPermissionDenied
    case sessionStartFailed

    /// What the phone tells the user when the Watch turns a request down.
    public var userMessage: String {
        switch self {
        case .alreadyActive:
            return {
                #if os(Linux)
                "Your Apple Watch is still finishing an earlier heart-rate session. Tap Connect again."
                #else
                String(localized: "Your Apple Watch is still finishing an earlier heart-rate session. Tap Connect again.", bundle: FeatureLocalization.bundle)
                #endif
            }()
        case .watchWorkoutActive:
            return "A workout is already running in Cladiron on your Apple Watch. End it there, then tap Connect."
        case .unavailable:
            return {
                #if os(Linux)
                "Heart rate isn’t available from your Apple Watch right now. Tap Connect to try again."
                #else
                String(localized: "Heart rate isn’t available from your Apple Watch right now. Tap Connect to try again.", bundle: FeatureLocalization.bundle)
                #endif
            }()
        case .unsupported:
            return {
                #if os(Linux)
                "This Apple Watch can’t stream heart rate to your iPhone."
                #else
                String(localized: "This Apple Watch can’t stream heart rate to your iPhone.", bundle: FeatureLocalization.bundle)
                #endif
            }()
        case .healthPermissionDenied:
            // The one case the user must act on the Watch: watchOS shows the
            // Health permission sheet only there.
            return {
                #if os(Linux)
                "Cladiron doesn’t have Health access on your Apple Watch yet. Open Cladiron on the Watch once to allow it, then tap Connect."
                #else
                String(localized: "Cladiron doesn’t have Health access on your Apple Watch yet. Open Cladiron on the Watch once to allow it, then tap Connect.", bundle: FeatureLocalization.bundle)
                #endif
            }()
        case .sessionStartFailed:
            return {
                #if os(Linux)
                "Your Apple Watch couldn’t start the workout. Tap Connect to try again."
                #else
                String(localized: "Your Apple Watch couldn’t start the workout. Tap Connect to try again.", bundle: FeatureLocalization.bundle)
                #endif
            }()
        }
    }
}

public struct WatchHRReply: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let accepted: Bool
    public let rejection: WatchHRRejection?

    public init(requestID: UUID, accepted: Bool, rejection: WatchHRRejection? = nil) {
        self.requestID = requestID
        self.accepted = accepted
        self.rejection = rejection
    }
}

public enum WatchHRConnectionState: Equatable, Sendable {
    case unavailable(reason: String)
    case actionRequired(message: String)
    /// Cladiron was not running on the Watch; the phone asked HealthKit to open
    /// it (`HKHealthStore.startWatchApp`) and is waiting for it to launch.
    case launchingWatchApp(requestID: UUID, startedAt: Date)
    case connecting(requestID: UUID, startedAt: Date)
    case waitingForSample(requestID: UUID, acknowledgedAt: Date)
    case live(requestID: UUID, bpm: Int, receivedAt: Date)
    case timedOut(message: String)
    case failed(message: String)
}

@MainActor @Observable
public final class WatchHRRelay {
    public private(set) var state: WatchHRConnectionState
    /// Kept independently from `state` so a timeout still retains enough
    /// identity to stop the Watch session that may be running remotely.
    private var requestID: UUID?

    /// The Watch resends its last reading every `WatchHRRelaySchedule
    /// .heartbeatInterval` when no new one arrives, so heart rate is stale only
    /// after three heartbeats have been missed.
    nonisolated public static let staleAfter: TimeInterval = 3 * WatchHRRelaySchedule.heartbeatInterval

    public init(initial: WatchHRConnectionState? = nil) {
        state = initial ?? .actionRequired(message: {
            #if os(Linux)
            "Tap Connect to connect your Apple Watch"
            #else
            String(localized: "Tap Connect to connect your Apple Watch", bundle: FeatureLocalization.bundle)
            #endif
        }())
    }
    /// Starts a request. `launchingWatchApp` when the phone is opening
    /// Cladiron on the Watch first; otherwise the Watch app is already running.
    public func begin(requestID: UUID = UUID(), launchingWatchApp: Bool = false, now: Date = Date()) {
        self.requestID = requestID
        state = launchingWatchApp
            ? .launchingWatchApp(requestID: requestID, startedAt: now)
            : .connecting(requestID: requestID, startedAt: now)
    }
    /// HealthKit reports the Watch app launched; it now has the workout and
    /// is connecting back to the phone.
    public func watchAppLaunched(now: Date = Date()) {
        if case .launchingWatchApp(let id, _) = state { state = .connecting(requestID: id, startedAt: now) }
    }
    /// The Watch accepted the request. Its reply can beat HealthKit's launch
    /// callback, so this also completes a launch in progress.
    public func acknowledged(now: Date = Date()) {
        switch state {
        case .launchingWatchApp(let id, _), .connecting(let id, _):
            state = .waitingForSample(requestID: id, acknowledgedAt: now)
        default:
            break
        }
    }
    @discardableResult public func receive(bpm: Int, requestID: UUID, now: Date = Date()) -> Bool {
        guard bpm > 0, bpm < 300 else { return false }
        switch state {
        case .launchingWatchApp(let id, _), .connecting(let id, _), .waitingForSample(let id, _):
            guard requestID == id else { return false }
            state = .live(requestID: id, bpm: bpm, receivedAt: now); return true
        case .live(let id, _, _):
            guard requestID == id else { return false }
            state = .live(requestID: id, bpm: bpm, receivedAt: now); return true
        case .timedOut, .failed, .actionRequired, .unavailable:
            // A timeout/failure means the transport went quiet, not that the
            // Watch workout was proven to have ended. Keep the request identity
            // so a later real sample can recover the phone UI after a transient
            // WatchConnectivity/Apple Fitness interruption.
            guard requestID == self.requestID else { return false }
            state = .live(requestID: requestID, bpm: bpm, receivedAt: now); return true
        }
    }
    /// Whether a rejected `start_workout` should be followed by an automatic
    /// stop-then-retry. Only `.alreadyActive` means the watch still owns a
    /// (probably stale) session the phone can tear down and start fresh; the
    /// other rejections are user/permission problems a retry would just hammer.
    public static func shouldRetryAfterStop(rejection: WatchHRRejection?) -> Bool {
        rejection == .alreadyActive
    }

    /// True from the request until the first reading: the Watch is being opened
    /// or its workout is starting. Restarting or stopping now would close it.
    public var isConnecting: Bool {
        switch state {
        case .launchingWatchApp, .connecting, .waitingForSample: return true
        default: return false
        }
    }

    /// The Watch has this request: it is connecting, streaming, or was streaming
    /// and has gone quiet for a moment. Leaving the Connect screen keeps it.
    public var holdsRequest: Bool {
        if case .live = state { return true }
        return isConnecting
    }

    /// The user tapped Connect again: show progress without losing the request.
    public func resumeConnecting(now: Date = Date()) {
        guard let requestID else { return }
        state = .connecting(requestID: requestID, startedAt: now)
    }

    /// What tapping Connect does for the state the link is in.
    public enum ConnectAction: Equatable, Sendable {
        /// Already live, or a request was made moments ago.
        case wait
        /// The Watch has this request: repair the link, never a second workout.
        case repair
        case start
    }

    public nonisolated static let justRequestedWindow: TimeInterval = 5

    /// `belongsToWorkout` is false when the link was made for a different phone
    /// workout. Its readings could never be recorded in this one, so a fresh
    /// request is made; the Watch keeps recording under the new name.
    public func connectAction(requestedType: String, currentType: String?, belongsToWorkout: Bool = true,
                              now: Date = Date()) -> ConnectAction {
        guard requestID != nil, requestedType == currentType, belongsToWorkout else { return .start }
        switch state {
        case .launchingWatchApp(_, let since), .connecting(_, let since), .waitingForSample(_, let since):
            return now.timeIntervalSince(since) < Self.justRequestedWindow ? .wait : .repair
        case .live: return freshBPM(at: now) == nil ? .repair : .wait
        case .timedOut: return .repair
        case .failed, .actionRequired, .unavailable: return .start
        }
    }

    public func timeout() {
        state = .timedOut(message: {
            #if os(Linux)
            "No heart rate arrived from your Apple Watch. Check that it’s on your wrist and unlocked, then tap Connect."
            #else
            String(localized: "No heart rate arrived from your Apple Watch. Check that it’s on your wrist and unlocked, then tap Connect.", bundle: FeatureLocalization.bundle)
            #endif
        }())
    }
    public func fail(_ message: String) { state = .failed(message: message) }
    public func cancel() {
        requestID = nil
        state = .actionRequired(message: {
            #if os(Linux)
            "Apple Watch HR is not connected"
            #else
            String(localized: "Apple Watch HR is not connected", bundle: FeatureLocalization.bundle)
            #endif
        }())
    }
    public var activeRequestID: UUID? {
        requestID
    }
    public func freshBPM(at now: Date = Date()) -> Int? {
        guard case .live(_, let bpm, let receivedAt) = state,
              now.timeIntervalSince(receivedAt) <= Self.staleAfter else { return nil }
        return bpm
    }
    public var freshBPM: Int? { freshBPM(at: Date()) }
}

extension WatchHRRelay {
    /// Why the phone would not apply a sample, or nil when it would. Lets the
    /// phone answer a mismatched sample with an explicit negative status.
    public func sampleRejection(requestID: UUID) -> String? {
        guard let active = activeRequestID else { return "inactive" }
        return active == requestID ? nil : "requestMismatch"
    }
}
