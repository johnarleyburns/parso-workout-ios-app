import Foundation
import Testing

/// Structural guards for the toolbar restructure: the Supporter badge leads,
/// one overflow menu trails, Strength/Cardio left the tab bar, the Progress
/// chips became a menu, and the Lifts method copy moved behind an info button.
struct HomeAndProgressToolbarGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func homeToolbarHasALeadingBadgeAndOneTrailingMenu() throws {
        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(home.contains("home.menu"))
        #expect(!home.contains("home.history"))
        #expect(!home.contains("home.settings"))
        #expect(home.contains("weekSurface?.open(.strength)"))
        #expect(home.contains("weekSurface?.open(.cardio)"))
        let leading = try #require(home.range(of: ".topBarLeading"))
        let badge = try #require(home.range(of: "supporterBadge"))
        #expect(leading.lowerBound < badge.lowerBound)
        let menu = try #require(home.range(of: "HomeMenuDestination.history"))
        #expect(badge.lowerBound < menu.lowerBound)
    }

    @Test func strengthAndCardioAreNotTabBarItems() throws {
        let root = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(!root.contains("SwiftUI.Tab(\"Strength\""))
        #expect(!root.contains("SwiftUI.Tab(\"Cardio\""))
        #expect(!root.contains("Label(\"Strength\""))
        #expect(!root.contains("Label(\"Cardio\""))
        #expect(root.contains("weekSurface.surface"))
        let surface = try source("Cadence/Cadence/App/WeekSurface.swift")
        #expect(surface.contains("case strength, cardio"))
        #expect(surface.contains("StrengthView()"))
        #expect(surface.contains("CardioWeekView()"))
    }

    /// Regression: opening Strength this week or Cardio this week crashed on
    /// device with EXC_BREAKPOINT. WeekSurfaceView wrapped StrengthView /
    /// CardioWeekView, which already own a NavigationStack for their external
    /// path, in a second NavigationStack. One stack only.
    @Test func weekSurfaceDoesNotDoubleNestNavigationStacks() throws {
        let surface = try source("Cadence/Cadence/App/WeekSurface.swift")
        #expect(!surface.contains("NavigationStack {"), "the inner week views already own the stack")
        #expect(surface.contains("StrengthView()"))
        #expect(surface.contains("CardioWeekView()"))

        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(home.contains("weekSurface.done"),
                "the embedded week surface needs its own Done button now that the outer stack is gone")
        #expect(home.contains("Button(\"Done\") { dismiss() }"))
    }

    /// Regression: the week-surface sheet is a separate presentation root.
    /// HomeView's dynamic-property pass reads the root-scoped observables even
    /// for Strength/Cardio surfaces, and a missing WarmupCoverController traps
    /// with EXC_BREAKPOINT during sheet presentation. Pin the explicit
    /// re-injection of every root environment the sheet needs.
    @Test func weekSurfaceSheetReinjectsRootEnvironment() throws {
        let root = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(root.contains("WeekSurfaceView(surface: surface)"))
        #expect(root.contains(".environment(warmupCover)"))
        #expect(root.contains(".environment(weekSurface)"))
        #expect(root.contains(".environment(model)"))
        #expect(root.contains(".environment(settings)"))
        #expect(root.contains(".environment(active)"))
        #expect(root.contains(".environment(contributions)"))
        #expect(root.contains(".environment(\\.rootTabSelection, $selection)"))
        #expect(root.contains(".environment(\\.modelContext, context)"))
        #expect(root.contains(".environment(\\.cadenceModelContainer, context.container)"))
    }

    @Test func progressSectionsLiveInOneMenu() throws {
        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(!progress.contains("pickerOnly"))
        #expect(progress.contains("ProgressSectionMenuButton"))
        let menu = try source("Cadence/Cadence/Features/Progress/ProgressSectionMenuButton.swift")
        #expect(menu.contains("progress.sectionMenu"))
        #expect(menu.contains("systemImage: \"checkmark\""))
    }

    @Test func liftsHeaderUsesTheWordLiftsWithMethodCopyBehindInfo() throws {
        let chart = try source("Cadence/Cadence/Features/Progress/ProgressStrengthChartView.swift")
        #expect(!chart.contains("Text(\"Charted lifts\")"))
        #expect(!chart.contains("dumbbell.fill"))
        #expect(chart.contains("Text(\"Lifts\")"))
        #expect(chart.contains("progress.strength.info"))
        #expect(chart.contains("Estimated 1RM trends"))
        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(!progress.contains("Estimated 1RM trends"))
    }
}
