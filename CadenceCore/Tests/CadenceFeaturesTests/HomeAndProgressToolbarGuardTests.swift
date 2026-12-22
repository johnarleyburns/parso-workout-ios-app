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

    @Test func todayHeaderHasHeartOnlySupporterAndOverflowMenu() throws {
        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(!home.contains("HomeTopBarActions"))
        #expect(!home.contains("home.history"))
        #expect(!home.contains("HomeMenuDestination"))
        #expect(home.contains("TodayScreenHeader("))
        #expect(home.contains("TodayNavigationBarModifier(hidden: surface == .today)"))

        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(header.contains("Image(systemName: badge.systemImage)"))
        #expect(!header.contains("Text(badge.text)"), "the Supporter badge is heart-only")
        #expect(header.contains(".accessibilityHint(\"Shows a thank-you message\")"))
        #expect(header.contains("accessibilityIdentifier(\"home.more\")"))
        #expect(header.contains(".cadenceStableMenu()"))
        #expect(!header.contains("History"))
        for label in ["Strength routines", "Yoga", "Saved workouts", "This Week",
                      "Fill the Gaps", "Easy options"] {
            #expect(header.contains("Label(\"\(label)\""), "missing overflow item \(label)")
        }

        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(
            atPath: root.appendingPathComponent(
                "Cadence/Cadence/Features/Home/HomeTopBarActions.swift").path),
                "the old History + Settings toolbar is replaced by the Today header")
    }

    @Test func thisWeekProgressMovedToTheDefaultProgressPage() throws {
        let header = try source("Cadence/Cadence/Features/Progress/ProgressView+WeeklyProgress.swift")
        #expect(header.contains("ProgressWeeklyIntentCard"))
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(!content.contains("Text(\"More…\")"))
        #expect(!content.contains("weekSurface?.open(row.kind == .strength ? .strength : .cardio)"))
    }

    @Test func progressThisWeekIsMapOrListWithAFullListLink() throws {
        let card = try source("Cadence/Cadence/Features/Progress/ProgressThisWeekCard.swift")
        #expect(card.contains("ProgressMuscleCoverageView"))
        #expect(card.contains("progress.thisWeek.more"))
        #expect(card.contains("MuscleCoverageFullListView"))
        #expect(!card.contains("panel == .front"))
        let coverage = try source("Cadence/Cadence/Features/Progress/ProgressMuscleCoverageView.swift")
        #expect(coverage.contains("case .map"))
        #expect(coverage.contains("case .list"))
        #expect(!coverage.contains("case .front"))
        #expect(!coverage.contains("case .back"))
    }

    @Test func liftsMenuIncludesEmptyDefaultsAndARemoveControl() throws {
        let chart = try source("Cadence/Cadence/Features/Progress/ProgressStrengthChartView.swift")
        #expect(chart.contains("pickerDefaultNames"))
        #expect(chart.contains("data.emptyLifts.filter"))
        #expect(chart.contains("progress.strength.remove."))
        #expect(chart.contains("ProgressStrengthSelection.pickerNames"))
    }

    @Test func quickCardioOpensThePickerBeforeRecording() throws {
        let launch = try source("Cadence/Cadence/Features/Home/HomeView+Launch.swift")
        let quick = try #require(launch.range(of: "func startQuickCardio()"))
        let next = try #require(launch.range(of: "func startQuickStartStrength"))
        let body = String(launch[quick.upperBound..<next.lowerBound])
        #expect(body.contains("cardioPickerPresented = true"))
        #expect(!body.contains("launch(.timer(.other)"))
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(dashboard.contains("showsCoachSays: !quickCardioFlow"))
        #expect(dashboard.contains("estimatedIntensity: pendingCardioEstimate"))
    }

    @Test func goalsAreReachableFromStrengthAndSettings() throws {
        let week = try source("Cadence/Cadence/Features/Home/HomeWeekDashboardSection.swift")
        #expect(week.contains("home.week.setGoals"))
        #expect(week.contains("Set target…"))
        let cardio = try source("Cadence/Cadence/Features/Home/HomeWeekDashboardSection+Cardio.swift")
        #expect(cardio.contains("home.week.cardio.setGoals"))
        #expect(cardio.contains("Set target…"))
        let settings = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(settings.contains("WeeklyGoalsView()"))
        #expect(settings.contains("settings.weeklyGoals"))
        let progress = try source("Cadence/Cadence/Features/Progress/ProgressThisWeekCard.swift")
        #expect(progress.contains("progress.thisWeek.setGoals"))
        #expect(progress.contains("WeeklyGoalsView()"))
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
        #expect(home.contains("CadenceToolbarIconButton(systemImage: \"checkmark\", label: \"Done\")"))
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
