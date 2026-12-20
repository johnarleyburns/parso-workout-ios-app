import Foundation
import Testing

/// CI simulator capture reliability guards. watchOS suspends an idle app and
/// catalog transitions can stall, so each Watch catalogue screen must be
/// captured from its own fresh launch.
struct ScreenshotCaptureReliabilityTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func watchCatalogCapturesEachScreenFromAFreshLaunch() throws {
        let script = try source("scripts/generate-watch-screenshots.sh")
        #expect(script.contains("Capture each screen from its own"))
        #expect(script.contains("-CadenceWatchScreenshotFilter \"^${raw}$\""))
        #expect(script.contains("rm -f \"$state\""))
        #expect(!script.contains("chunk_size=12"))
    }
}
