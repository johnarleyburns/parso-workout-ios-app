import CadenceFeatures
import Foundation

/// Small, versioned live-display HR packet carried over the mirrored
/// `HKWorkoutSession`. Transport only: the durable outbox stays the source of truth.
public struct WatchHRMirrorPacket: Codable, Equatable, Sendable {
    public static let version = 1
    public let protocolVersion: Int
    public let phoneWorkoutSessionID: UUID
    public let watchRequestID: UUID
    public let captureEpoch: UUID
    public let sampleEnd: TimeInterval
    public let bpm: Double

    public init(phoneWorkoutSessionID: UUID, watchRequestID: UUID,
                captureEpoch: UUID, sampleEnd: TimeInterval, bpm: Double) {
        self.protocolVersion = Self.version
        self.phoneWorkoutSessionID = phoneWorkoutSessionID
        self.watchRequestID = watchRequestID
        self.captureEpoch = captureEpoch
        self.sampleEnd = sampleEnd
        self.bpm = bpm
    }

    public var isValid: Bool {
        protocolVersion == Self.version && bpm.isFinite
            && bpm >= WatchHRMessage.minimumBPM && bpm <= WatchHRMessage.maximumBPM
            && sampleEnd.isFinite && sampleEnd > 0
    }
}

/// Pure scoping/freshness decision for a mirror packet.
public enum WatchHRMirrorRouting {
    /// The phone workout identity mirrored HR is scoped to: the strength session when
    /// one is active, otherwise the live phone-cardio session. Never strength-only.
    public static func activeSessionID(strength: UUID?, cardio: UUID?) -> UUID? { strength ?? cardio }

    /// The phone cardio workout heart rate may belong to, or nil. A cardio record
    /// can outlive its workout: it is restored after a relaunch without its
    /// recorder, and kept after an automatic end. Such a leftover used to claim
    /// the Watch request made for the next strength workout, whose readings were
    /// then filed under the old cardio workout and lost.
    public static func ownedCardioSessionID(_ id: UUID?, isFinished: Bool, hasRecorder: Bool,
                                            isInUse: Bool) -> UUID? {
        guard !isFinished, hasRecorder, isInUse else { return nil }
        return id
    }

    /// The workout live heart rate belongs to. The Connect screen and warm-up run
    /// before any workout exists, so the identity reserved for the Watch request
    /// comes first; without it mirrored and queued readings were thrown away there.
    public static func liveSessionID(requested: UUID?, workout: UUID?) -> UUID? { requested ?? workout }

    public enum Decision: Equatable, Sendable {
        case accept
        case rejectedInvalid
        case rejectedRoute
        case stale
    }

    public static func decide(
        _ packet: WatchHRMirrorPacket,
        activeSessionID: UUID?,
        activeRequestID: UUID?,
        routeCaptureEpoch: UUID?,
        now: Date,
        staleAfter: TimeInterval = WatchHRRelay.staleAfter
    ) -> Decision {
        guard packet.isValid else { return .rejectedInvalid }
        guard packet.phoneWorkoutSessionID == activeSessionID,
              packet.watchRequestID == activeRequestID,
              packet.captureEpoch == routeCaptureEpoch else { return .rejectedRoute }
        guard now.timeIntervalSince1970 - packet.sampleEnd <= staleAfter else { return .stale }
        return .accept
    }

    public static func decode(_ chunks: [Data]) -> [WatchHRMirrorPacket] {
        chunks.compactMap { try? JSONDecoder().decode(WatchHRMirrorPacket.self, from: $0) }
    }
}
