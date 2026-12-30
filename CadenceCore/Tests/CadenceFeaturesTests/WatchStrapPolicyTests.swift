import Foundation
import Testing
import CadenceCore
@testable import CadenceWorkoutFeatures

/// Owner, 2026-12-27: "above Start a connect strap, optionally overriding the
/// watch and using bluetooth", and the date and weather on one baseline.
@Suite struct WatchStrapPolicyTests {
    @Test func aConnectedStrapReplacesTheWrist() {
        #expect(!WatchStrapPolicy.usesWrist(source: .bluetooth, isStrapConnected: true))
    }

    @Test func theWristMeasuresUntilAStrapConnectsAndWhenItDrops() {
        #expect(WatchStrapPolicy.usesWrist(source: .bluetooth, isStrapConnected: false))
        #expect(WatchStrapPolicy.usesWrist(source: .appleWatch, isStrapConnected: false))
        #expect(WatchStrapPolicy.usesWrist(source: .appleWatch, isStrapConnected: true))
    }

    @Test func theRowSaysWhatIsHappening() {
        #expect(WatchStrapPolicy.link(source: .appleWatch, isStrapConnected: false, isLost: false) == .off)
        #expect(WatchStrapPolicy.link(source: .bluetooth, isStrapConnected: false, isLost: false) == .searching)
        #expect(WatchStrapPolicy.link(source: .bluetooth, isStrapConnected: false, isLost: true) == .disconnected)
        #expect(WatchStrapPolicy.link(source: .bluetooth, isStrapConnected: true, isLost: false) == .connected)
    }

    @Test func aStrapIsKeptForTheWorkoutAndReleasedWithoutOne() {
        #expect(!WatchStrapPolicy.shouldRelease(startPagesShown: 1, isWorkoutRunning: false))
        #expect(!WatchStrapPolicy.shouldRelease(startPagesShown: 0, isWorkoutRunning: true))
        #expect(WatchStrapPolicy.shouldRelease(startPagesShown: 0, isWorkoutRunning: false))
    }

    @Test func everyCardioStartPageButSwimOffersTheStrapRightAboveStart() throws {
        #expect(!WatchStrapPolicy.offersStrap(for: .swim))
        #expect(WatchStrapPolicy.offersStrap(for: .run) && WatchStrapPolicy.offersStrap(for: .walk))
        for (file, start) in [("WatchCardioSetupView+Page.swift", "startButton(title: buttonTitle)"),
                              ("WatchCardioModeViews.swift", "Text(\"Start\")"),
                              ("WatchRaceViews.swift", "Button(kind.legs[0].raceVerb, action: start)")] {
            let page = try text("Cadence/Cadence Watch App Watch App/\(file)")
            let row = try #require(page.range(of: "WatchStrapRow()"), "\(file)")
            let button = try #require(page.range(of: start), "\(file)")
            #expect(row.upperBound < button.lowerBound, "\(file)")
        }
    }

    @Test func wristReadingsStayOutWhileTheStrapIsConnected() throws {
        let manager = try text("Cadence/Cadence Watch App Watch App/WatchWorkoutManager.swift")
        #expect(manager.contains("if let bpm = sample.bpm, usesWristHeartRate"))
        let live = try text("Cadence/Cadence Watch App Watch App/WatchWorkoutManager+LiveHeartRate.swift")
        #expect(live.contains("isActive || isMonitoring, usesWristHeartRate, bpm > 0"))
        let polling = try text("Cadence/Cadence Watch App Watch App/WatchWorkoutManager+HeartRatePolling.swift")
        #expect(polling.contains("guard usesWristHeartRate, let reading"))
    }

    @Test func dateAndWeatherShareABaseline() throws {
        let row = try text("Cadence/Cadence/Features/Home/HomeView+WeatherDate.swift")
        #expect(row.contains("HStackLayout(alignment: .firstTextBaseline"))
    }

    /// Owner, 2026-12-27 21:45: the date is the same size as the weather.
    @Test func dateAndWeatherShareOneTextSize() throws {
        let row = try text("Cadence/Cadence/Features/Home/HomeView+WeatherDate.swift")
        for role in ["bodySemibold", "captionSemibold"] {
            #expect(row.contains("row(.\(role)) { weather(full, display: display, role: .\(role)) }"))
        }
        #expect(row.contains("Text(verbatim: dateText)\n                .cadenceFont(role)"))
    }

    private func text(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
}
