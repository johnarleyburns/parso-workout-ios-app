import Foundation
import Testing
@testable import CadenceCore

/// Field test 2026-12-25: Review lift froze the Watch, because showing the first
/// exercise name decoded the whole exercise database on the main thread.
struct ExerciseNameTableTests {
    @Test func theSmallNameFilesMatchTheDatabase() {
        var expected: [String: [String: String]] = [:]
        for exercise in TrainingEngineBridge.localizedExerciseNames {
            let names = Set([exercise.canonical, exercise.englishName] + exercise.englishAliases)
            for (locale, translation) in exercise.translations {
                for name in names where expected[locale]?[name.normalizedExerciseName] == nil {
                    expected[locale, default: [:]][name.normalizedExerciseName] = translation.preferred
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
