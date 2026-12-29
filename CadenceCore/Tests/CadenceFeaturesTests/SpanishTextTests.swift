import Foundation
import Testing

/// Field test 2026-12-29: the Find page was titled "encontrar" in Spanish.
struct SpanishTextTests {
    private let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    private func spanish(_ path: String) throws -> [String: String] {
        let data = try Data(contentsOf: root.appending(path: path))
        let catalog = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: [String: Any]])
        return strings.compactMapValues { entry in
            let language = (entry["localizations"] as? [String: Any])?["es"] as? [String: Any]
            return (language?["stringUnit"] as? [String: Any])?["value"] as? String
        }
    }

    @Test func findIsBuscar() throws {
        #expect(try spanish("Cadence/Cadence/Localizable.xcstrings")["Find"] == "Buscar")
    }

    @Test(arguments: ["Cadence/Cadence/Localizable.xcstrings",
                      "Cadence/Cadence Watch App Watch App/Localizable.xcstrings",
                      "CadenceCore/Sources/CadenceFeatures/Resources/Localizable.xcstrings",
                      "CadenceCore/Sources/CadenceCore/Resources/Localizable.xcstrings"])
    func labelsStartWithACapital(path: String) throws {
        // Units, weekdays and Apple's own spelling are lowercase in Spanish.
        let lowercase: Set<String> = ["Optional bpm", "Min", "Phone unavailable",
                                      "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        for (english, text) in try spanish(path) where !lowercase.contains(english) {
            guard english.first?.isUppercase == true, let first = text.first else { continue }
            #expect(!first.isLowercase, "\(english): \(text)")
        }
    }
}
