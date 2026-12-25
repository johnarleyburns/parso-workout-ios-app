import Foundation
import Testing
@testable import CadenceCore
@testable import CadencePhoneFeatures

/// Every language in languages.json reaches the app's links and its exercise data.
struct LanguageCoverageTests {
    private struct List: Decodable {
        struct Language: Decodable { let app: String; let site: String }
        let languages: [Language]
    }

    private func languages() throws -> [List.Language] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try JSONDecoder().decode(List.self, from: Data(contentsOf: root.appendingPathComponent("languages.json"))).languages
    }

    @Test func theAppOpensTheWebsiteInItsOwnLanguage() throws {
        let list = try languages()
        #expect(MarketingSite.folders == Dictionary(uniqueKeysWithValues: list.map { ($0.app, $0.site) }))
        #expect(MarketingSite.home(for: "pt-BR").absoluteString.hasSuffix("/pt-br/"))
        #expect(MarketingSite.home(for: "xx").absoluteString == MarketingSite.base)
    }

    @Test func everyExerciseIsTranslatedIntoEveryLanguage() throws {
        let codes = try languages().map(\.app).filter { !$0.hasPrefix("en") }
        for record in TrainingEngineBridge.exerciseRecords where !record.instructions.isEmpty {
            for code in codes {
                #expect(record.localizedInstructions[code]?.isEmpty == false, "\(record.name): \(code)")
            }
        }
    }
}
