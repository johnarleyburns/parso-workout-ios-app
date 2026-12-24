import Foundation
import Testing

/// Field test 2026-12-24: every label on Today starts on one left edge, with
/// icons on the right.
struct HomeTextAlignmentTests {
    private func home(_ name: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Cadence/Cadence/Features/Home/\(name)"),
                          encoding: .utf8)
    }

    @Test func greetingDateStartAndTilesShareTheCardTextEdge() throws {
        let inset = ".padding(.leading, CadenceTheme.cardInset)"
        #expect(try home("TodayRedesignViews.swift").contains(inset))
        #expect(try home("HomeView+WeatherDate.swift").contains(".padding(.horizontal, CadenceTheme.cardInset)"))
        // START and the tile labels.
        let controls = try home("HomeWorkoutStartControls.swift")
        #expect(controls.components(separatedBy: inset).count - 1 == 2)
    }

    @Test func tilesAndTheExtraWorkoutPutTextBeforeTheIcon() throws {
        let controls = try home("HomeWorkoutStartControls.swift")
        let label = try #require(controls.range(of: "Text(tile.title)"))
        let tileIcon = try #require(controls.range(of: "Image(systemName: tile.symbol)"))
        #expect(label.lowerBound < tileIcon.lowerBound)

        let extra = try home("HomeRecommendAnotherWorkoutCard.swift")
        let title = try #require(extra.range(of: "Text(recommendation.title)"))
        let icon = try #require(extra.range(of: "Image(systemName: recommendation.symbol)"))
        #expect(title.lowerBound < icon.lowerBound)
        #expect(extra.contains("An optional extra workout for you"))
        #expect(!extra.contains("Recommend another workout"))
    }
}
