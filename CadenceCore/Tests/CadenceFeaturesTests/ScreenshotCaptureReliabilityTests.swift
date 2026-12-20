import Foundation
import Testing

/// CI simulator capture reliability guards. watchOS suspends a non-workout
/// app after roughly two minutes, so the Watch catalogue must be captured in
/// bounded chunks from fresh launches.
struct ScreenshotCaptureReliabilityTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func watchCatalogChunksFreshLaunchesWithinFrontmostTimeout() throws {
        let script = try source("scripts/generate-watch-screenshots.sh")
        #expect(script.contains("chunk_size=12"))
        #expect(script.contains("watchOS returns the system face after ~2 minutes"))
        #expect(script.contains("while [ \"$index\" -lt \"${#screens[@]}\" ]; do"))
        #expect(script.contains("-CadenceWatchScreenshotFilter \"$filter\""))
        #expect(script.contains("rm -f \"$state\""))
    }
}
