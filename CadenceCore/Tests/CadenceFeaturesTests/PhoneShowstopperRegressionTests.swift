import Foundation
import Testing

/// Regression guards for the phone launch freeze and menu flicker showstoppers.
/// Rendered behavior still needs the device checklist in the PR; these keep the
/// heavy startup work off the main actor, keep non-selected tabs from mounting
/// at launch, and stop menus inheriting unrelated animation transactions.
struct PhoneShowstopperRegressionTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func rootTabsDeferUntilSelected() throws {
        let root = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(root.contains("@State private var mountedTabs: Set<Tab> = [.home]"))
        #expect(root.contains("mountedTabs.contains(.calendar)"))
        #expect(root.contains("mountedTabs.contains(.progress)"))
        #expect(root.contains("mountedTabs.contains(.search)"))
        #expect(root.contains(".onChange(of: selection) { _, tab in"))
        #expect(root.contains("mountedTabs.insert(tab)"))
        #expect(root.contains("CalendarView()"))
        #expect(root.contains("AdaptiveProgressRoot()"))
        #expect(root.contains("FindExercisesView()"))
    }

    @Test func homeRecommendationBuildsOffTheMainActor() throws {
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        let generateStart = try #require(recommendation.range(of: "func generateHomeRecommendation("))
        let generateEnd = try #require(recommendation.range(of: "func showAnotherHomeRecommendation",
                                                          range: generateStart.upperBound..<recommendation.endIndex))
        let generate = String(recommendation[generateStart.lowerBound..<generateEnd.lowerBound])
        #expect(generate.contains("async"))
        #expect(generate.contains("Task.detached"))
        let detached = try #require(generate.range(of: "Task.detached"))
        let input = try #require(generate.range(of: "HomeRecommendationInput.make("))
        let engine = try #require(generate.range(of: "HomeRecommendationEngine.recommend(input:"))
        #expect(detached.lowerBound < input.lowerBound)
        #expect(input.lowerBound < engine.lowerBound)
        #expect(generate.contains("HomeRecommendationInput.loadHistory("))
        #expect(generate.contains("guard !Task.isCancelled"))

        let models = try source("CadenceCore/Sources/CadencePhoneFeatures/HomeRecommendationInput+Models.swift")
        #expect(models.contains("public static func loadHistory("))
        let engineSource = try source("CadenceCore/Sources/CadencePhoneFeatures/HomeRecommendationEngine.swift")
        #expect(engineSource.contains("public static func prewarm()"))
        let app = try source("Cadence/Cadence/CadenceApp.swift")
        #expect(app.contains("HomeRecommendationEngine.prewarm()"))
    }

    @Test func startControlsDoNotRepeatTheAllCardioQuery() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(!controls.contains("private var cardioWorkouts"))
        #expect(!controls.contains("@Query(sort: \\CardioWorkout.start, order: .reverse)"))
        #expect(controls.contains("let recentCardioTypes: [WorkoutType]"))
        #expect(controls.contains("if width > 0, width != usableWidth"))
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("recentCardioTypes: recentCardioTypes"))
    }

    @Test func progressPreparationDoesNotWalkSetsOnMain() throws {
        let preparation = try source("Cadence/Cadence/Features/Progress/ProgressView+Preparation.swift")
        #expect(!preparation.contains("let inputs = activeSessions.map"))
        #expect(preparation.contains("Task.detached"))
        #expect(preparation.contains("ModelContext(container)"))
        #expect(preparation.contains("cadenceModelContainer"))
        let view = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(view.contains("@Environment(\\.cadenceModelContainer)"))
    }

    @Test func homeToastAnimationIsNotAttachedToTheWholeDashboard() throws {
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(dashboard.contains("HomeContributionToastHost"))
        #expect(!dashboard.contains("value: contributions.showToast"))
    }

    @Test func everyMenuOptsOutOfInheritedAnimationTransactions() throws {
        let shared = try source("Cadence/Cadence/Shared/GlassSupport.swift")
        #expect(shared.contains("func cadenceStableMenu()"))
        #expect(shared.contains(".transaction { $0.animation = nil }"))

        let appRoot = root().appendingPathComponent("Cadence/Cadence")
        guard let enumerator = FileManager.default.enumerator(
            at: appRoot, includingPropertiesForKeys: nil) else {
            Issue.record("could not enumerate \(appRoot.path)")
            return
        }
        var menuCount = 0
        var stableCount = 0
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            menuCount += text.components(separatedBy: "Menu {").count - 1
            menuCount -= text.components(separatedBy: "contextMenu {").count - 1
            stableCount += text.components(separatedBy: ".cadenceStableMenu()").count - 1
        }
        #expect(menuCount > 0)
        #expect(stableCount >= menuCount,
                "every SwiftUI Menu must opt out with cadenceStableMenu()")
    }
}
