import Foundation

/// Localizes DB++ exercise instructions without changing canonical stored
/// English instructions or export identity. Locale resolution is
/// requested locale -> base language -> English.
public struct ExerciseInstructionsLocalizer: Sendable {
    public static let shared = ExerciseInstructionsLocalizer()

    private let byName: [String: [String: [String]]]
    private let bySourceID: [String: [String: [String]]]

    init(records: [TrainingEngineBridge.ExerciseRecord]? = nil) {
        let records = records ?? TrainingEngineBridge.exerciseRecords
        var byName: [String: [String: [String]]] = [:]
        var bySourceID: [String: [String: [String]]] = [:]
        for record in records {
            var translations = record.localizedInstructions
            if !record.instructions.isEmpty { translations["en"] = record.instructions }
            guard !translations.isEmpty else { continue }
            byName[Self.key(record.name)] = translations
            bySourceID[record.exerciseId] = translations
        }
        self.byName = byName
        self.bySourceID = bySourceID
    }

    public func instructions(for canonicalName: String,
                             sourceExerciseID: String? = nil,
                             locale: Locale = .current) -> [String] {
        let translations = sourceExerciseID.flatMap { bySourceID[$0] }
            ?? byName[Self.key(canonicalName)]
        guard let translations else { return [] }
        for key in ExerciseNameLocalizer.lookupKeys(for: locale) {
            if let lines = translations[key], !lines.isEmpty { return lines }
        }
        return []
    }

    public var localizedExerciseCount: Int { byName.count }

    private static func key(_ value: String) -> String {
        value.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}
