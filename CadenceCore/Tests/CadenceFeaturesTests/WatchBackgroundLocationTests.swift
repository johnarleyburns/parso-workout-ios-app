import Foundation
import Testing

/// Field test 2026-12-25: Start run crashed on the Watch, because the release job
/// dropped the location background mode that the source plist has.
struct WatchBackgroundLocationTests {
    private func source(_ path: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    @Test func theReleasedWatchAppMayUseLocationInTheBackground() throws {
        let release = try source(".github/workflows/ios.yml")
        #expect(release.contains("Add :UIBackgroundModes:1 string location"))
    }

    @Test func backgroundUpdatesAreOnlyRequestedWhenTheBundleAllowsThem() throws {
        let recorder = try source("Cadence/Cadence Watch App Watch App/WatchRouteRecorder.swift")
        for line in recorder.split(separator: "\n") where line.contains("allowsBackgroundLocationUpdates") {
            #expect(line.contains("if Self.mayRunInBackground"), "\(line)")
        }
    }
}
