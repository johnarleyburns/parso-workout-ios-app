import Foundation
import Testing

struct HomeCoachStableLayoutGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func coachCardReservesOneStableSlotWithRequiredIdentifiers() throws {
        let card = try source("Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift")
        #expect(!card.contains("loadingBody"))
        #expect(card.contains("HomeCoachLayout.metrics"))
        #expect(card.contains("home.coachSays.slot"))
        #expect(card.contains("home.coachSays.preview"))
        #expect(card.contains("home.coachSays.conditions"))
        #expect(card.contains("allowsHitTesting(false)"))
        #expect(card.contains("accessibilityHidden(true)"))
        #expect(card.contains("transaction { $0.animation = nil }") || card.contains("transaction { $0.disablesAnimations = true }"))
    }

    @Test func dashboardUsesFixedSecondarySlotAndNoDuplicateResumeHero() throws {
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(dashboard.contains("home.coachSays.secondary"))
        #expect(!dashboard.contains("if presentation.intent == .liveOrResume, resumeSession != nil"))
        #expect(!dashboard.contains("if presentation.intent == .scheduled,\n               let alternate = presentation.alternateRoute"))
        #expect(dashboard.contains("coachSaysPanel"))
        #expect(!dashboard.contains("TodayWeekRingsCard"))
        #expect(!dashboard.contains("TodayIndoorAlternativeCard"))
        #expect(dashboard.contains("performHomeCoachAlternate"))
    }

    @Test func startControlsExposeStableAnchor() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("home.start.anchor"))
    }
}
