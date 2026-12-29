import Foundation
import Testing
@testable import CadenceCore

/// Field test 2026-12-25: Review lift froze the Watch, because showing the first
/// exercise name decoded the whole exercise database on the main thread.
struct ExerciseNameTableTests {
    /// The names Cladiron shows, by source name and language.
    private func ownNames() throws -> [String: [String: String]] {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("scripts/exercise-names.json"))
        return try JSONDecoder().decode([String: [String: String]].self, from: data)
    }

    /// 2026-12-29: names were put together word by word, "Hyperextensions mit no hyperextension Bank".
    @Test func everyExerciseHasItsOwnNameInEveryLanguage() throws {
        let names = try ownNames()
        let languages = ["de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"]
        for exercise in TrainingEngineBridge.localizedExerciseNames {
            for language in languages {
                #expect(names[exercise.canonical]?[language]?.isEmpty == false,
                        "\(exercise.canonical) has no name in \(language)")
            }
        }
        for language in languages {
            let shown = names.values.compactMap { $0[language] }
            #expect(Set(shown).count == shown.count, "two exercises have the same name in \(language)")
        }
        #expect(ExerciseNameLocalizer().localizedName(for: "Hyperextensions With No Hyperextension Bench",
                                                      locale: Locale(identifier: "de"))
                    == "Hyperextensions ohne Hyperextension-Bank")
    }

    @Test func theSmallNameFilesMatchTheDatabase() throws {
        let own = try ownNames()
        var expected: [String: [String: String]] = [:]
        for exercise in TrainingEngineBridge.localizedExerciseNames {
            let names = Set([exercise.canonical, exercise.englishName] + exercise.englishAliases)
            for (locale, translation) in exercise.translations {
                for name in names where expected[locale]?[name.normalizedExerciseName] == nil {
                    expected[locale, default: [:]][name.normalizedExerciseName] 
                        = own[exercise.canonical]?[locale] ?? translation.preferred
                }
            }
        }
        #expect(!expected.isEmpty)
        for (locale, names) in expected {
            #expect(ExerciseNameLocalizer.catalogNames(locale: locale) == names,
                    "Run scripts/build-exercise-names.py: \(locale) is out of date")
        }
    }

    @Test func showingANameNeverDecodesTheDatabase() throws {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<3 { root.deleteLastPathComponent() }
        let source = try String(contentsOf: root.appendingPathComponent(
            "Sources/CadenceCore/ExerciseNameLocalizer.swift"), encoding: .utf8)
        let start = try #require(source.range(of: "public init(data:"))
        let end = try #require(source.range(of: "public func searchTerms"))
        #expect(!source[start.lowerBound..<end.lowerBound].contains("TrainingEngineBridge"))
        #expect(!source[start.lowerBound..<end.lowerBound].contains("catalogAliases"))
    }
}
