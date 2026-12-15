import Foundation
import Testing

struct HomeObservationIsolationGuardTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CadenceFeaturesTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // CadenceCore
            .deletingLastPathComponent() // repo root
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func observationBarLoadsThroughCachedBackgroundService() throws {
        let bar = try source("Cadence/Cadence/Features/Home/HomeObservationsBar.swift")
        #expect(bar.contains("HomeObservationSnapshotService.shared.resolve"))
        #expect(bar.contains("HomeObservationSnapshotService.shared.restoreLatest"))
        #expect(bar.contains("payload.suggestions != suggestions"))
        #expect(!bar.contains("refreshCoachSnapshot"))
        #expect(!bar.contains("ModelContext("))
        #expect(!bar.contains("WorkoutRepository"))
        #expect(!bar.contains("HomeRecommendation"))
    }

    @Test func observationServiceDoesFetchAndBuildOffMainActor() throws {
        let service = try source("CadenceCore/Sources/CadencePhoneFeatures/HomeObservationSnapshotService.swift")
        #expect(service.contains("Task.detached"))
        #expect(service.contains("await cache.cached"))
        #expect(service.contains("await cache.save"))
        #expect(!service.contains("@MainActor"))
        #expect(!service.contains("HomeCoachModel.snapshotAsync"))
    }

    @Test func assessmentSaveNotifiesObservationRefresh() throws {
        let record = try source("Cadence/Cadence/Features/Plan/RecordAssessmentView.swift")
        #expect(record.contains("NotificationCenter.default.post(name: .assessmentHistoryChanged"))
        let bar = try source("Cadence/Cadence/Features/Home/HomeObservationsBar.swift")
        #expect(bar.contains("for: .assessmentHistoryChanged"))
        #expect(bar.contains("for: .workoutHistoryChanged"))
    }
}
