import Foundation
import Testing
import CadenceCore
@testable import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Structural guards for the Watch main-actor audit: heavy file I/O, plist/JSON
/// decoding, catalog expansion, and SwiftData history reads stay off the main
/// actor on Home, Lift/Cardio suggestion, Yoga, and strength startup faces.
struct WatchMainActorAuditGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // CadenceFeaturesTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // CadenceCore
            .deletingLastPathComponent() // repo root
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    @Test func homeSuggestedStrengthDecodesMirrorOffMain() throws {
        let lift = try watch("WatchHomeSuggestedStrengthView.swift")
        #expect(lift.contains("Task.detached"))
        #expect(lift.contains("WatchMesocycleMirrorStore().load()"))
        #expect(!lift.contains("guard let envelope = WatchMesocycleMirrorStore().load()"))
        let detached = try #require(lift.range(of: "Task.detached"))
        let store = try #require(lift.range(of: "WatchMesocycleMirrorStore().load()"))
        #expect(detached.lowerBound < store.lowerBound)
    }

    @Test func cardioSuggestReviewDecodesMirrorOffMain() throws {
        let view = try watch("WatchCardioSuggestReviewView.swift")
        #expect(view.contains("Task.detached"))
        #expect(!view.contains("guard let envelope = WatchMesocycleMirrorStore().load()"))
        let detached = try #require(view.range(of: "Task.detached"))
        let store = try #require(view.range(of: "WatchMesocycleMirrorStore().load()"))
        #expect(detached.lowerBound < store.lowerBound)
    }

    @Test func watchYogaPlansAreExpandedOffMainAndCached() throws {
        let view = try watch("WatchYogaHomeView.swift")
        #expect(view.contains("@State private var plans: [YogaRoutinePlan] = []"))
        #expect(view.contains("ForEach(plans)"))
        #expect(!view.contains("ForEach(YogaRoutinePlanBuilder.plans"))
        #expect(view.contains(".task(id: locale.identifier)"))
        #expect(view.contains("Task.detached"))
        let detached = try #require(view.range(of: "Task.detached"))
        let builder = try #require(view.range(of: "YogaRoutinePlanBuilder.plans"))
        #expect(detached.lowerBound < builder.lowerBound)
        #expect(view.contains("YogaCatalogCache.shared.catalog()"))
    }

    @Test func strengthStartupReadsRecentHistoryOffMain() throws {
        let view = try watch("WatchStrengthView.swift")
        #expect(view.contains(".task { await startIfNeeded() }"))
        #expect(view.contains("private func startIfNeeded() async"))
        #expect(view.contains("await recentDefaultRepScheme() ?? WorkoutRepScheme.fallback"))
        #expect(!view.contains("let recent: [WorkoutSession]"))
        let helper = try #require(view.range(of: "private func recentDefaultRepScheme() async"))
        let helperBody = String(view[helper.lowerBound...].prefix(900))
        #expect(helperBody.contains("Task.detached"))
        #expect(helperBody.contains("WorkoutRepository.recentSessions(bg, limit: 20)"))
        #expect(helperBody.contains("WorkoutRepScheme.lastUsed"))
    }

    @Test func mirrorTransferAndRevisionReadsRunOffMain() throws {
        let manager = try watch("WatchWorkoutManager.swift")
        #expect(!manager.contains("mesocycleMirrorRevision: String? = WatchMesocycleMirrorStore().currentRevision"))
        #expect(manager.contains("loadMesocycleMirrorRevisionInBackground()"))

        let suggestion = try watch("WatchWorkoutManager+CoachSuggestion.swift")
        #expect(suggestion.contains("func loadMesocycleMirrorRevisionInBackground()"))
        #expect(suggestion.contains("func applyMesocycleMirrorFile(at url: URL)"))
        #expect(suggestion.contains("func requestMirrorIfRevisionMismatch(_ revision: String)"))
        #expect(suggestion.components(separatedBy: "Task.detached").count - 1 >= 3)

        let sync = try watch("WatchWorkoutManagerSync.swift")
        #expect(!sync.contains("revision != WatchMesocycleMirrorStore().currentRevision"))
        #expect(sync.contains("requestMirrorIfRevisionMismatch(revision)"))
        #expect(sync.contains("self.applyMesocycleMirrorFile(at: url)"))
    }

    @Test func watchHomeRecentCardioStopsAfterVisibleSlots() throws {
        let rows = try watch("WatchHomeChoiceRows.swift")
        #expect(rows.contains("if recent.count == HomeRecentCardioChoices.visibleLimit { break }"))
        #expect(!rows.contains("let logged = cardioWorkouts"))
        #expect(HomeRecentCardioChoices.visibleLimit == 3)
        #expect(HomeRecentCardioChoices.recent(["run", "run", "walk", "cycle", "swim"]) == ["run", "walk", "cycle"])
    }
}
