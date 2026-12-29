import Foundation

/// Localizes exercise instructions without changing canonical stored English
/// instructions or export identity. Locale resolution is
/// requested locale -> base language -> English.
///
/// Cladiron's languages have their own instructions in
/// `Resources/ExerciseInstructions/<language>.json`, by the exercise's source name.
/// They replace the database's machine translations; edit them there. Every other
/// language, and English, still comes from the database.
public struct ExerciseInstructionsLocalizer: Sendable {
    public static let shared = ExerciseInstructionsLocalizer()

    /// The four exercises whose database id is not simply their name.
    private static let namesByID = [
        "squatpressmachine": "Machine Squat Press",
        "squatlungemachine": "Machine Squat-Lunge",
        "bandankledorsiflexion": "Band-Resisted Ankle Dorsiflexion",
        "bandexternalrotation90abduction": "Band External Rotation at 90 Degrees Abduction"
    ].mapValues(key)

    /// Own instructions of the languages this device shows; another one is read
    /// when a caller asks for it.
    private let own: [String: [String: [String]]]
    private let records: Records?

    init(records: [TrainingEngineBridge.ExerciseRecord]? = nil) {
        self.records = records.map(Records.init)
        own = records == nil
            ? Dictionary(ExerciseNameLocalizer.lookupKeys(for: .current)
                .map { ($0, Self.ownInstructions(language: $0)) }, uniquingKeysWith: { first, _ in first })
            : [:]
    }

    public func instructions(for canonicalName: String,
                             sourceExerciseID: String? = nil,
                             locale: Locale = .current) -> [String] {
        for language in ExerciseNameLocalizer.lookupKeys(for: locale) {
            if records == nil {
                let table = own[language] ?? Self.ownInstructions(language: language)
                if let lines = Self.lines(in: table, name: canonicalName, id: sourceExerciseID) { return lines }
            }
            let database = records ?? Records.database
            if let lines = database.translations(name: canonicalName, id: sourceExerciseID)?[language],
               !lines.isEmpty { return lines }
        }
        return []
    }

    public var localizedExerciseCount: Int { (records ?? Records.database).byName.count }

    /// One language's own instructions, by `key`. Empty for a language without a file.
    static func ownInstructions(language: String) -> [String: [String]] {
        guard let url = Bundle.module.url(forResource: language, withExtension: "json",
                                          subdirectory: "ExerciseInstructions"),
              let data = try? Data(contentsOf: url),
              let table = try? JSONDecoder().decode([String: [String]].self, from: data) else { return [:] }
        return Dictionary(table.map { (key($0.key), $0.value) }, uniquingKeysWith: { first, _ in first })
    }

    /// The exercise's lines in one language's own instructions; its id goes before its name.
    static func lines(in table: [String: [String]], name: String, id: String?) -> [String]? {
        id.map(key).flatMap { table[namesByID[$0] ?? $0] } ?? table[key(name)]
    }

    /// Letters and digits only, so "3/4 Sit-Up" and its id "3_4_Sit-Up" are the same.
    static func key(_ value: String) -> String {
        String(value.lowercased().filter { $0.isLetter || $0.isNumber })
    }

    /// The database's instructions. Reading them decodes all of it, so it only
    /// happens for a language without its own file.
    private struct Records: Sendable {
        static let database = Records(TrainingEngineBridge.exerciseRecords)

        let byName: [String: [String: [String]]]
        private let bySourceID: [String: [String: [String]]]

        init(_ records: [TrainingEngineBridge.ExerciseRecord]) {
            var byName: [String: [String: [String]]] = [:]
            var bySourceID: [String: [String: [String]]] = [:]
            for record in records {
                var translations = record.localizedInstructions
                if !record.instructions.isEmpty { translations["en"] = record.instructions }
                guard !translations.isEmpty else { continue }
                byName[record.name.normalizedExerciseName] = translations
                bySourceID[record.exerciseId] = translations
            }
            self.byName = byName
            self.bySourceID = bySourceID
        }

        func translations(name: String, id: String?) -> [String: [String]]? {
            id.flatMap { bySourceID[$0] } ?? byName[name.normalizedExerciseName]
        }
    }
}
