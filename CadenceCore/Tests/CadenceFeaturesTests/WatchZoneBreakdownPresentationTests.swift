import Foundation
import Testing
@testable import CadenceWorkoutFeatures

/// Guards for the Watch saved-cardio follow-up: zone bar values show raw whole
/// minutes with no unit, colon, or seconds, and stay compact beside the bars.
struct WatchZoneBreakdownPresentationTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func watch(_ name: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(
            "Cadence/Cadence Watch App Watch App/\(name)"), encoding: .utf8)
    }

    @Test func zoneLabelsAreRawWholeMinutesWithoutUnitsOrSeconds() {
        #expect(WatchZoneBreakdownPresentation.label(seconds: 0) == "0")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 29) == "0")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 30) == "1")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 59) == "1")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 60) == "1")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 90) == "2")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 149) == "2")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 600) == "10")
        #expect(WatchZoneBreakdownPresentation.label(seconds: 3600) == "60")
        for seconds in [0.0, 29.0, 59.0, 90.0, 600.0, 3600.0] {
            let label = WatchZoneBreakdownPresentation.label(seconds: seconds)
            #expect(!label.contains(":"))
            #expect(!label.contains("min"))
            #expect(Int(label) != nil)
        }
    }

    @Test func watchZoneBreakdownUsesCompactRawMinuteLabels() throws {
        let view = try watch("WatchLiveHeartChart.swift")
        #expect(view.contains("WatchZoneBreakdownPresentation.label(seconds: zone.1)"))
        #expect(!view.contains("String(format: \"%d:%02d\""))
        #expect(view.contains(".frame(width: 26, alignment: .trailing)"))
    }

    @Test func cardioSavedTitlesRemainInTheTopLeftToolbar() throws {
        for name in ["WatchCardioSummaryView.swift", "WatchIntervalSummaryView.swift"] {
            let view = try watch(name)
            #expect(view.contains(".watchScreenTitle(ticker: savedTitle, showsBack: false)"), "\(name)")
            #expect(!view.contains("Text(savedTitle)"), "\(name)")
        }
    }
}
