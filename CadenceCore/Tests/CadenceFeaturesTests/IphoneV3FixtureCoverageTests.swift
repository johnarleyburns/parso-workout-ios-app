import Foundation
import Testing

struct IphoneV3FixtureCoverageTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ path: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(path), encoding: .utf8)
    }

    @Test func everyReferencePIdHasADeterministicTestOnlyFixtureEntry() throws {
        let fixtures = try source("Cadence/Cadence/App/PhoneScreenshotV3Fixtures.swift")
        let catalog = try source("Cadence/Cadence/App/PhoneScreenshotCatalog.swift")
        #expect(fixtures.contains("#if DEBUG"))
        #expect(fixtures.contains("struct PhoneV3Fixture: Equatable, Sendable"))
        #expect(fixtures.contains("static let referenceClock = \"2026-12-18T09:41:00-05:00\""))
        let pattern = #/PhoneV3Fixture\(id: "(P\d\d)", screen: \.([A-Za-z0-9_]+), scenario: "([^"]+)", clockISO8601: referenceClock\)/#
        let matches = fixtures.matches(of: pattern)
        #expect(matches.count == 93, "expected one fixture per P01–P93 design state")
        let ids = matches.map { String($0.output.1) }
        #expect(ids == (1...93).map { String(format: "P%02d", $0) })
        #expect(Set(ids).count == 93)
        for match in matches {
            let screen = String(match.output.2)
            let scenario = String(match.output.3)
            #expect(catalog.contains("case \(screen) = \""), "\(screen) must be a catalog screen")
            #expect(!scenario.isEmpty)
        }
    }

    @Test func ownerMapCoversEveryPIdRangeAndNamesPrimaryV3Gates() throws {
        let map = try source("docs/implementation/screenshot-owner-map.md")
        #expect(map.contains("P01–P06"))
        #expect(map.contains("P76–P78"))
        #expect(map.contains("P79"))
        #expect(map.contains("P80"))
        #expect(map.contains("P81"))
        #expect(map.contains("P82–P84"))
        #expect(map.contains("P85–P86"))
        #expect(map.contains("P87"))
        #expect(map.contains("P88–P93"))
        #expect(map.contains("PhoneScreenshotCatalog.swift"))
    }
}
