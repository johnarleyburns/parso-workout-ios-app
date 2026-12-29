import Foundation
import Testing
@testable import CadenceCore

/// 2026-12-29: the exercise database's instructions were translated by a machine,
/// "drive through your heels" became "conduce" and a drill became a "Bohrmaschine".
struct ExerciseInstructionsTests {
    private let languages = ["de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"]

    @Test func everyExerciseHasItsOwnInstructionsInEveryLanguage() {
        let described = TrainingEngineBridge.exerciseRecords.filter { !$0.instructions.isEmpty }
        #expect(described.count > 900)
        for language in languages {
            let own = ExerciseInstructionsLocalizer.ownInstructions(language: language)
            #expect(own.count == described.count, "\(language)")
            #expect(own.values.allSatisfy { lines in
                !lines.isEmpty && lines.allSatisfy { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            }, "\(language) has an empty line")
            for record in described {
                let byID = ExerciseInstructionsLocalizer.lines(in: own, name: "", id: record.exerciseId)
                let byName = ExerciseInstructionsLocalizer.lines(in: own, name: record.name, id: nil)
                #expect(byID != nil && byID == byName, "\(record.name) in \(language)")
                #expect(byName != record.instructions, "\(record.name) is still English in \(language)")
            }
        }
    }

    @Test func theNameAloneFindsTheSameInstructions() {
        for (name, id) in [("Machine Squat Press", "Squat_Press_Machine"), ("Pullups", "Pullups")] {
            let german = Locale(identifier: "de")
            let byName = ExerciseInstructionsLocalizer.shared.instructions(for: name, locale: german)
            #expect(!byName.isEmpty)
            #expect(byName == ExerciseInstructionsLocalizer.shared.instructions(
                for: "Renamed", sourceExerciseID: id, locale: german))
        }
    }

    /// Words that only a machine would use here, and the other form of address.
    @Test func noMachineTranslationSlips() throws {
        let wrong = [
            "de": #"\b(du|dein\w*|dich|dir|Bohrmaschine|Predigerbank|Schmiedemaschine|Entführ\w*)\b"#,
            "es": #"\b(usted|ustedes|predicador|herrero|secuestrador\w*|conduc\w+|terneros?)\b"#,
            "fr": #"\b(tu|tes|toi|prédicateur|forgeron|ravisseurs?|pièges?|perceuse|condui\w*|plomb)\b"#,
            "nl": #"\b(u|uw|prediker|smidmachine|ontvoerder\w*|rijd\w*|loden|geprononceerde?)\b"#,
            "pt-BR": #"\b(pregador|ferreiro|sequestrador\w*|armadilhas?|furadeira|broca|dirigindo|dirija|chumbo)\b"#,
            "zh-Hans": "您|伴侣|铁匠|陷阱|钻头|绑架|驾驶|[a-z]{3,} [a-z]{3,} [a-z]{3,}",
            "zh-Hant": "您|伴侶|鐵匠|陷阱|鑽頭|綁架|駕駛|[a-z]{3,} [a-z]{3,} [a-z]{3,}"
        ]
        for (language, pattern) in wrong {
            let expression = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
            for (name, lines) in ExerciseInstructionsLocalizer.ownInstructions(language: language) {
                for line in lines {
                    let range = NSRange(line.startIndex..., in: line)
                    #expect(expression.firstMatch(in: line, range: range) == nil, "\(language) \(name): \(line)")
                }
            }
        }
    }
}
