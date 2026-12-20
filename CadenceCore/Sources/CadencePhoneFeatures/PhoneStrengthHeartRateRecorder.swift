import CadenceFeatures
import Foundation
#if canImport(SwiftData)
import SwiftData
#endif
#if canImport(OSLog)
import OSLog
#endif
import CadenceCore
import CadenceWorkoutFeatures

/// One real physiological measurement. `observedAt` is the measurement's own end
/// time (never the receipt time); relay heartbeats/retries must reuse the
/// original `observedAt` and so deduplicate instead of manufacturing coverage.
public struct HeartRateObservation: Equatable, Sendable {
    public var source: HeartRateObservationSource
    public var observedAt: Date
    public var bpm: Double
    public var requestID: UUID?
    public var sampleID: String?
    public init(source: HeartRateObservationSource, observedAt: Date, bpm: Double,
                requestID: UUID? = nil, sampleID: String? = nil) {
        self.source = source; self.observedAt = observedAt; self.bpm = bpm
        self.requestID = requestID; self.sampleID = sampleID
    }
}

public enum HeartRateRecordOutcome: Equatable, Sendable {
    case accepted
    case duplicate
    case rejected(Reason)
    public enum Reason: String, Sendable {
        case invalidBPM, invalidTimestamp, beforeSession, afterSession
    }
}

/// Session-owned collector for phone-owned strength heart rate. It is keyed to
/// one `WorkoutSession` and is deliberately independent of any SwiftUI view:
/// observations are captured at the transport event and written to the session
/// (`hrSamplesData`), so minimize/reopen, view recreation and process recovery
/// cannot erase them. Re-adopting a session re-reads the persisted series, so
/// nothing is double counted.
///
/// Storage bound: at most `maximumStoredSamples` points. Past that, adjacent
/// pairs are merged keeping the higher BPM of each pair, which at most doubles
/// the spacing (preserving extrema and coverage shape) and is deterministic.
@MainActor
public final class PhoneStrengthHeartRateRecorder {
    public static let minimumBPM = 20.0
    public static let maximumBPM = 250.0
    public static let maximumStoredSamples = 4000
    /// Accepted observations buffered before a periodic write to the store.
    public static let flushBatchSize = 6
    /// Minimum wall-clock gap between automatic writes. Watch HR can arrive in
    /// durable batches every 10 s; committing SwiftData on every batch put a
    /// main-actor store save on the screen's critical path every few seconds.
    public static let minimumFlushInterval: TimeInterval = 60
    /// Hard cap on buffered samples: forces a write even if the supplied clock
    /// moved backwards (or tests inject synthetic timestamps).
    public static let maximumBufferedSamples = 120
    /// Tolerance for clock skew around the session boundaries.
    public static let boundaryTolerance: TimeInterval = 5

    #if canImport(OSLog)
    private static let log = Logger(subsystem: "guru.parso.cadence", category: "PhoneHeartRate")
    #endif

    public let sessionID: UUID
    private let session: WorkoutSession
    private let save: () throws -> Void
    private var samples: [HRSamplePoint]
    private var knownIDs = Set<String>()
    private var unflushed = 0
    private var lastFlushAt: Date
    public private(set) var source: HeartRateObservationSource?
    /// True when a write failed and data is held in memory awaiting retry.
    public private(set) var persistencePending = false
    /// Sample count at the last successful finalize; repeated finish/recovery
    /// calls with nothing new are no-ops (idempotent).
    private var finalizedCount: Int?

    public init(session: WorkoutSession, save: (() throws -> Void)? = nil) {
        self.session = session
        self.sessionID = session.id
        #if canImport(SwiftData)
        self.save = save ?? { try session.modelContext?.save() }
        #else
        self.save = save ?? {}
        #endif
        self.samples = session.hrSamplePoints.sorted { $0.t < $1.t }
        self.lastFlushAt = Date()
    }

    /// Read-only live snapshot, ordered by time.
    public var snapshot: [HRSamplePoint] { samples }

    /// True while accepted observations have not yet reached the store.
    public var hasUnflushedSamples: Bool { unflushed > 0 || persistencePending }

    @discardableResult
    public func record(_ obs: HeartRateObservation, now: Date = Date()) -> HeartRateRecordOutcome {
        guard obs.bpm.isFinite, obs.bpm >= Self.minimumBPM, obs.bpm <= Self.maximumBPM else {
            return .rejected(.invalidBPM)
        }
        guard obs.observedAt.timeIntervalSince1970.isFinite else { return .rejected(.invalidTimestamp) }
        let t = (obs.observedAt.timeIntervalSince(session.date) * 1000).rounded() / 1000
        guard t >= -Self.boundaryTolerance else { return .rejected(.beforeSession) }
        let ceiling = (session.endedAt ?? now).timeIntervalSince(session.date) + Self.boundaryTolerance
        guard t <= ceiling else { return .rejected(.afterSession) }
        let clampedT = max(0, t)

        if let id = obs.sampleID {
            guard knownIDs.insert(id).inserted else {
                #if canImport(OSLog)
                Self.log.debug("observation deduplicated (identity)")
                #endif
                return .duplicate
            }
        }
        if samples.contains(where: { abs($0.t - clampedT) < 0.0005 }) {
            #if canImport(OSLog)
            Self.log.debug("observation deduplicated (timestamp)")
            #endif
            return .duplicate
        }
        finalizedCount = nil
        samples.append(HRSamplePoint(t: clampedT, bpm: obs.bpm.rounded()))
        samples.sort { $0.t < $1.t }
        if samples.count > Self.maximumStoredSamples { downsample() }
        source = obs.source
        unflushed += 1
        #if canImport(OSLog)
        Self.log.debug("observation accepted, count \(self.samples.count, privacy: .public)")
        #endif
        if persistencePending
            || unflushed >= Self.maximumBufferedSamples
            || (unflushed >= Self.flushBatchSize
                && now.timeIntervalSince(lastFlushAt) >= Self.minimumFlushInterval) {
            _ = flush(at: now)
        }
        return .accepted
    }

    /// Writes the series to the session and saves. Returns false (keeping the
    /// data in memory and flagged pending) when the store write fails. A no-op
    /// when nothing new was accepted so duplicate Watch replays cannot force
    /// an unchanged SwiftData commit.
    @discardableResult
    public func flush(at now: Date = Date()) -> Bool {
        guard unflushed > 0 || persistencePending else { return true }
        let previous = session.hrSamplesData
        session.hrSamplePoints = samples
        do {
            try save()
            unflushed = 0
            persistencePending = false
            lastFlushAt = now
            #if canImport(OSLog)
            Self.log.debug("persisted, count \(self.samples.count, privacy: .public)")
            #endif
            return true
        } catch {
            session.hrSamplesData = previous
            persistencePending = true
            #if canImport(OSLog)
            Self.log.error("persistence failed, held pending")
            #endif
            return false
        }
    }

    /// Mandatory final flush. On success stores the guideline split from the
    /// persisted series. Returns false if persistence is pending, in which case
    /// the caller must not present a final zero-cardio result.
    @discardableResult
    public func finalize(profile: CardioIntensityProfile, at date: Date = Date()) -> Bool {
        guard flush(at: date) else { return false }
        guard !samples.isEmpty else { return true }
        if finalizedCount == samples.count { return true }
        // A user-confirmed manual cardio override stays authoritative: the
        // measured series is kept, but the override is not silently erased.
        let manual = session.isManualCardioMinutesOverride
        let explicit = session.hasManualCardioMinutesOverride
        let manualSummary = session.intensitySummary
        let prior = (hr: session.hrSamplesData, coverage: session.hrCoverageData,
                     summary: session.intensitySummaryData, override: session.hasManualCardioMinutesOverride,
                     updatedAt: session.updatedAt)
        session.recordHeartRate(samples, profile: profile,
                                source: source?.coverageSource ?? .phone, at: date)
        if manual {
            session.hasManualCardioMinutesOverride = explicit
            session.intensitySummary = manualSummary
        }
        do { try save() } catch {
            // Compensate: a failed save must not leave a half-applied summary.
            session.hrSamplesData = prior.hr
            session.hrCoverageData = prior.coverage
            session.intensitySummaryData = prior.summary
            session.hasManualCardioMinutesOverride = prior.override
            session.updatedAt = prior.updatedAt
            persistencePending = true
            #if canImport(OSLog)
            Self.log.error("finalize save failed, prior state restored")
            #endif
            return false
        }
        finalizedCount = samples.count
        let gap = zip(samples, samples.dropFirst()).map { $1.t - $0.t }.max() ?? 0
        #if canImport(OSLog)
        Self.log.debug("finalized, maximum gap \(Int(gap), privacy: .public)s")
        #endif
        return true
    }

    private func downsample() {
        var out: [HRSamplePoint] = []
        out.reserveCapacity(samples.count / 2 + 1)
        var i = 0
        while i < samples.count {
            if i + 1 < samples.count {
                let a = samples[i], b = samples[i + 1]
                out.append(a.bpm >= b.bpm ? a : b)
            } else {
                out.append(samples[i])
            }
            i += 2
        }
        samples = out
    }
}
