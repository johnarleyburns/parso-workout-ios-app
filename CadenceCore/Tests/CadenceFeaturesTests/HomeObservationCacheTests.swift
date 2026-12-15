import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct HomeObservationCacheTests {
    private func url() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("home-observations-\(UUID().uuidString).json")
    }

    private func suggestion(_ id: String, title: String = "Title") -> HomeSuggestion {
        HomeSuggestion(
            id: id,
            category: .progress,
            title: title,
            message: "Message \(id)",
            citationID: "schoenfeld2021",
            sourceClaimKey: "insight:\(id)",
            priority: 1,
            confidence: 2)
    }

    private func payload(fingerprint: String = "fp-1", dayKey: String = "2026-12-15",
                         generatedAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
                         suggestions: [HomeSuggestion]? = nil) -> HomeObservationPayload {
        HomeObservationPayload(
            fingerprint: fingerprint,
            dayKey: dayKey,
            generatedAt: generatedAt,
            suggestions: suggestions ?? [suggestion("assessment.pullupMax")])
    }

    @Test func suggestionRoundTripsThroughCodable() throws {
        let original = suggestion("assessment.pullupMax")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HomeSuggestion.self, from: data)
        #expect(decoded == original)
    }

    @Test func cacheRoundTripsAndKeepsLatestSameDayPayload() async {
        let u = url(); defer { try? FileManager.default.removeItem(at: u) }
        let store = HomeObservationCacheStore(fileURL: u)
        let earlier = payload(fingerprint: "fp-old", dayKey: "2026-12-15",
                              generatedAt: Date(timeIntervalSince1970: 1_800_000_000))
        let newer = payload(fingerprint: "fp-new", dayKey: "2026-12-15",
                            generatedAt: Date(timeIntervalSince1970: 1_800_000_100),
                            suggestions: [suggestion("assessment.pullupMax", title: "Updated")])
        await store.save(earlier)
        await store.save(newer)

        let oldCached = await store.cached(fingerprint: "fp-old")
        let newCached = await store.cached(fingerprint: "fp-new")
        let sameDay = await store.latest(dayKey: "2026-12-15")
        let otherDay = await store.latest(dayKey: "2026-12-16")
        #expect(oldCached == earlier)
        #expect(newCached == newer)
        #expect(sameDay == newer)
        #expect(otherDay == nil)
    }

    @Test func freshInstanceReadsPersistedEntriesAndEvictsOldest() async {
        let u = url(); defer { try? FileManager.default.removeItem(at: u) }
        let store = HomeObservationCacheStore(fileURL: u)
        for index in 0..<(HomeObservationCacheStore.maxEntries + 2) {
            await store.save(payload(fingerprint: "fp-\(index)",
                                     generatedAt: Date(timeIntervalSince1970: 1_800_000_000 + Double(index))))
        }

        let reopened = HomeObservationCacheStore(fileURL: u)
        let evictedZero = await reopened.cached(fingerprint: "fp-0")
        let evictedOne = await reopened.cached(fingerprint: "fp-1")
        let retainedTwo = await reopened.cached(fingerprint: "fp-2")
        let last = "fp-\(HomeObservationCacheStore.maxEntries + 1)"
        let retainedLast = await reopened.cached(fingerprint: last)
        #expect(evictedZero == nil)
        #expect(evictedOne == nil)
        #expect(retainedTwo != nil)
        #expect(retainedLast != nil)
    }

    @Test func nilFileURLStaysMemoryOnly() async {
        let store = HomeObservationCacheStore(fileURL: nil)
        await store.save(payload())
        let cached = await store.cached(fingerprint: "fp-1")
        let latest = await store.latest(dayKey: "2026-12-15")
        #expect(cached != nil)
        #expect(latest != nil)
    }

    @Test func fingerprintIsStableAndChangesWithEvidenceSettingsAndDay() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let base = HomeObservationSettingsSnapshot(
            goal: .strength, experience: .intermediate, formula: .epley,
            schedule: .default, profile: .empty, userAge: 35,
            cardioMaximumHROverride: nil, overrideWeekKey: nil)
        let input = HomeObservationFingerprintInput(
            now: now,
            settings: base,
            passiveSamples: [],
            sessions: ["session-a:100"],
            cardio: [],
            assessments: ["assessment-a:20"],
            readiness: [])

        let first = HomeObservationFingerprint.make(input)
        let second = HomeObservationFingerprint.make(input)
        #expect(first == second)

        var changedSettings = base
        changedSettings.goal = .hypertrophy
        let changedGoal = HomeObservationFingerprintInput(
            now: now, settings: changedSettings, passiveSamples: [],
            sessions: input.sessions, cardio: input.cardio,
            assessments: input.assessments, readiness: input.readiness)
        #expect(HomeObservationFingerprint.make(changedGoal) != first)

        let changedAssessment = HomeObservationFingerprintInput(
            now: now, settings: base, passiveSamples: [],
            sessions: input.sessions, cardio: input.cardio,
            assessments: ["assessment-a:21"], readiness: input.readiness)
        #expect(HomeObservationFingerprint.make(changedAssessment) != first)

        let nextDay = HomeObservationFingerprintInput(
            now: now.addingTimeInterval(86_400), settings: base, passiveSamples: [],
            sessions: input.sessions, cardio: input.cardio,
            assessments: input.assessments, readiness: input.readiness)
        #expect(HomeObservationFingerprint.make(nextDay) != first)
    }

    @Test func observationHelperMatchesDashboardSuggestions() {
        let snapshot = CoachSnapshotBuilder.build(
            sessions: [], cardio: [], assessments: [], hasPainToday: false,
            goal: .strength, experience: .intermediate, formula: .epley,
            schedulePreferences: CoachSchedulePreferences(), profile: .empty)
        let fromDashboard = HomeDashboardPresenter.make(
            snapshot: snapshot, schedule: .default, goal: .strength,
            experience: .intermediate, userAge: nil).suggestions
        let fromHelper = HomeDashboardPresenter.observations(snapshot: snapshot)
        #expect(fromHelper == fromDashboard)
    }
}
