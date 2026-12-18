#if canImport(SwiftData)
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation
import SwiftData

/// Background, content-addressed observation builder. Nothing here runs on the
/// main actor: metadata fingerprinting, SwiftData fetching, the Coach pipeline,
/// observation projection, and cache I/O all execute inside detached utility
/// tasks or this actor's isolated cache. Callers receive one immutable payload.
public actor HomeObservationSnapshotService {
    public static let shared = HomeObservationSnapshotService(
        cache: HomeObservationCacheStore(fileURL: HomeObservationCacheStore.defaultFileURL()))

    private struct ResolvedMetadata: Sendable {
        let fingerprint: String
        let dayKey: String
    }

    private let cache: HomeObservationCacheStore
    private var inFlight: [String: Task<HomeObservationPayload?, Never>] = [:]

    public init(cache: HomeObservationCacheStore) {
        self.cache = cache
    }

    /// Latest durable same-day payload for first paint. Reads cache memory/disk
    /// on the actor, not on the main actor.
    public func restoreLatest() async -> HomeObservationPayload? {
        let now = Date()
        return await cache.latest(dayKey: HomeObservationFingerprint.dayKey(for: now))
    }

    /// Resolves the current observation list. A content-fingerprint cache hit
    /// avoids the full history fetch and Coach pipeline entirely. Concurrent
    /// callers for the same fingerprint share one detached build.
    public func resolve(container: ModelContainer,
                        settings: HomeObservationSettingsSnapshot,
                        passiveSamples: [PassiveReadinessSample]) async -> HomeObservationPayload? {
        let now = Date()
        return await resolve(container: container, settings: settings,
                             passiveSamples: passiveSamples, now: now)
    }

    public func resolve(container: ModelContainer,
                        settings: HomeObservationSettingsSnapshot,
                        passiveSamples: [PassiveReadinessSample],
                        now: Date) async -> HomeObservationPayload? {
        let metadata = await Task.detached(priority: .utility) {
            Self.metadataFingerprint(container: container, settings: settings,
                                     passiveSamples: passiveSamples, now: now)
        }.value
        guard let metadata else { return nil }

        if let cached = await cache.cached(fingerprint: metadata.fingerprint) {
            return cached
        }
        if let running = inFlight[metadata.fingerprint] {
            if let payload = await running.value { return payload }
            inFlight.removeValue(forKey: metadata.fingerprint)
        }
        let task = Task.detached(priority: .utility) { () -> HomeObservationPayload? in
            Self.buildPayload(container: container, settings: settings,
                              passiveSamples: passiveSamples, now: now,
                              fingerprint: metadata.fingerprint,
                              dayKey: metadata.dayKey)
        }
        inFlight[metadata.fingerprint] = task
        let payload = await task.value
        inFlight.removeValue(forKey: metadata.fingerprint)
        if let payload {
            await cache.save(payload)
        }
        return payload
    }

    /// Lightweight metadata-only read to fingerprint the full input state
    /// without faulting set relationships or running the Coach pipeline.
    private static func metadataFingerprint(container: ModelContainer,
                                            settings: HomeObservationSettingsSnapshot,
                                            passiveSamples: [PassiveReadinessSample],
                                            now: Date) -> ResolvedMetadata? {
        let context = ModelContext(container)
        let sessions: [WorkoutSession]
        let cardio: [CardioWorkout]
        let assessments: [Assessment]
        let readiness: [ReadinessEntry]
        do {
            sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
            cardio = try context.fetch(FetchDescriptor<CardioWorkout>())
            assessments = try context.fetch(FetchDescriptor<Assessment>())
            readiness = try context.fetch(FetchDescriptor<ReadinessEntry>())
        } catch {
            return nil
        }
        let sessionStamps = sessions.map {
            "\($0.id.uuidString):\(stamp($0.updatedAt)):\(stamp($0.date)):\(stamp($0.endedAt)):\(stamp($0.deletedAt))"
        }
        let cardioStamps = cardio.map {
            "\($0.id.uuidString):\(stamp($0.updatedAt)):\(stamp($0.start)):\(stamp($0.end)):\(stamp($0.deletedAt))"
        }
        let assessmentStamps = assessments.map {
            "\($0.id.uuidString):\(stamp($0.updatedAt)):\(stamp($0.date)):\($0.kind):\(String($0.value.bitPattern)):\($0.exerciseName ?? "")"
        }
        let readinessStamps = readiness.map {
            "\($0.id.uuidString):\(stamp($0.updatedAt)):\(stamp($0.date)):\($0.hasPainOrIllnessConcern ? "pain" : "ok")"
        }
        let input = HomeObservationFingerprintInput(
            now: now, settings: settings, passiveSamples: passiveSamples,
            sessions: sessionStamps, cardio: cardioStamps,
            assessments: assessmentStamps, readiness: readinessStamps)
        return ResolvedMetadata(
            fingerprint: HomeObservationFingerprint.make(input),
            dayKey: HomeObservationFingerprint.dayKey(for: now))
    }

    private static func buildPayload(container: ModelContainer,
                                     settings: HomeObservationSettingsSnapshot,
                                     passiveSamples: [PassiveReadinessSample],
                                     now: Date,
                                     fingerprint: String,
                                     dayKey: String) -> HomeObservationPayload? {
        let context = ModelContext(container)
        let sessions: [WorkoutSession]
        let cardio: [CardioWorkout]
        let assessments: [Assessment]
        let readiness: [ReadinessEntry]
        do {
            sessions = try WorkoutRepository.allSessions(context)
            cardio = try WorkoutRepository.allCardio(context)
            assessments = try context.fetch(FetchDescriptor<Assessment>())
            readiness = try context.fetch(FetchDescriptor<ReadinessEntry>())
        } catch {
            return nil
        }
        let policy: PlanningConstraintPolicy =
            settings.overrideWeekKey == AppSettings.weekKey(for: now) ? .meetDeficits : .safe
        let snapshot = HomeCoachModel.snapshot(
            sessions: sessions, cardio: cardio, assessments: assessments,
            readiness: readiness, goal: settings.goal,
            experience: settings.experience, formula: settings.formula,
            schedule: settings.schedule, profile: settings.profile,
            passiveSamples: passiveSamples, userAge: settings.userAge,
            cardioMaximumHROverride: settings.cardioMaximumHROverride,
            now: now, constraintPolicy: policy)
        return HomeObservationPayload(
            fingerprint: fingerprint,
            dayKey: dayKey,
            generatedAt: now,
            suggestions: HomeDashboardPresenter.observations(snapshot: snapshot))
    }

    private static func stamp(_ date: Date?) -> String {
        guard let date else { return "-" }
        return String(date.timeIntervalSinceReferenceDate.bitPattern)
    }
}
#endif
