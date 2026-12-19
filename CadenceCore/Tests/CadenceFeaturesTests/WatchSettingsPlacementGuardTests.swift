import Foundation
import Testing

/// The Watch Home face exposes Settings as a real row at the very bottom of the
/// home list instead of a non-clickable gear overlay.
struct WatchSettingsPlacementGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func watchHomeUsesSettingsRowAtBottomAndNoGearOverlay() throws {
        let root = try source("Cadence/Cadence Watch App Watch App/WatchRootView.swift")
        let rows = try source("Cadence/Cadence Watch App Watch App/WatchHomeChoiceRows.swift")
        #expect(!root.contains("WatchStatusRowTrailingOverlay {"),
                "Home must not keep the non-clickable gear overlay")
        let combined = root + "\n" + rows
        #expect(combined.contains("NavigationLink { WatchSettingsView() }"),
                "Settings navigation must live inside the home list")
        #expect(combined.components(separatedBy: "accessibilityIdentifier(\"watch.settings\")").count - 1 == 1)
        let listStart = try #require(root.range(of: "private var launcherList: some View"))
        let listChunk = String(root[listStart.lowerBound...])
        let choices = try #require(listChunk.range(of: "homeWorkoutChoiceRows("))
        let settings = try #require(listChunk.range(of: "settingsRow"))
        #expect(choices.lowerBound < settings.lowerBound,
                "Settings row must be at the bottom, after the workout choices")
        #expect(rows.contains("var settingsRow: some View")
                && rows.contains("accessibilityIdentifier(\"watch.settings\")")
                && rows.contains("WatchLauncherRowLabel("))
    }
}
