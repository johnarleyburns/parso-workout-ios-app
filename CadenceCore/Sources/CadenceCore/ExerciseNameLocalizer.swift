import Foundation

/// Localizes DB++ exercise names without changing the canonical stored name or
/// search key. DB++ supplies translated catalog names at their recorded review
/// status; the sidecar retains app-specific names, with English fallback.
public struct ExerciseNameLocalizer: Sendable {
    public static let launchLocales = ["en", "en-GB", "de", "es", "fr", "nl", "pt-BR",
                                       "zh-Hans", "zh-Hant", "ja", "ko", "hi", "ar", "he",
                                       "ru", "it"]

    public static let shared = ExerciseNameLocalizer()

    /// App-specific names, by canonical name and locale. They win over the catalog's.
    private let names: [String: [String: String]]
    /// The catalog's names, by locale and canonical name. Only the languages this
    /// device can show are kept; another one is read when a caller asks for it.
    private let tables: [String: [String: String]]
    private let usesCatalog: Bool

    /// Reads small files only. The 19 MB database behind them is never decoded for
    /// a name: doing that on the first screen with exercises froze the Watch.
    public init(data: Data? = nil) {
        names = (try? JSONDecoder().decode([String: [String: String]].self,
            from: data ?? Self.sidecarData())) ?? [:]
        usesCatalog = data == nil
        tables = data == nil
            ? Dictionary(Self.lookupKeys(for: .current).map { ($0, Self.catalogNames(locale: $0)) },
                         uniquingKeysWith: { first, _ in first })
            : [:]
    }

    public func localizedName(for canonicalName: String, locale: Locale = .current) -> String {
        let key = canonicalName.normalizedExerciseName
        for tag in Self.lookupKeys(for: locale) {
            if let name = names[key]?[tag] { return name }
            guard usesCatalog else { continue }
            if let name = (tables[tag] ?? Self.catalogNames(locale: tag))[key] { return name }
        }
        return canonicalName
    }

    /// Search includes the requested translation and the canonical English
    /// aliases, without changing the stored exercise identity. This one does read
    /// the full database, so callers build their search index off the main thread.
    public func searchTerms(for canonicalName: String, locale: Locale = .current) -> [String] {
        let key = canonicalName.normalizedExerciseName
        let aliases = usesCatalog ? Self.catalogAliases[key] : nil
        return [localizedName(for: canonicalName, locale: locale)]
            + Self.lookupKeys(for: locale).flatMap { aliases?[$0] ?? [] }
    }

    private static let catalogAliases: [String: [String: [String]]] = {
        var result: [String: [String: [String]]] = [:]
        for exercise in TrainingEngineBridge.localizedExerciseNames {
            for name in Set([exercise.canonical, exercise.englishName] + exercise.englishAliases) {
                for (locale, translation) in exercise.translations {
                    result[name.normalizedExerciseName, default: [:]][locale] = translation.aliases
                }
            }
        }
        return result
    }()

    /// One language's names, written by `scripts/build-exercise-names.py`.
    static func catalogNames(locale: String) -> [String: String] {
        guard let url = Bundle.module.url(forResource: locale, withExtension: "json",
                                          subdirectory: "ExerciseNames"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }

    /// Sidecar keys use BCP-47 tags ("pt-BR", "zh-Hant"), while `Locale.identifier`
    /// is ICU-style ("pt_BR", "zh-Hant_TW"), so try script and region forms too.
    static func lookupKeys(for locale: Locale) -> [String] {
        let identifier = locale.identifier.replacingOccurrences(of: "_", with: "-")
        let language = locale.language.languageCode?.identifier
            ?? identifier.split(separator: "-").first.map(String.init) ?? identifier
        var keys = [identifier]
        if let script = locale.language.script?.identifier { keys.append("\(language)-\(script)") }
        if let region = locale.region?.identifier { keys.append("\(language)-\(region)") }
        if language == "zh", locale.language.script == nil {
            // zh-TW / zh-HK default to Traditional, other Chinese regions to Simplified.
            let region = locale.region?.identifier
            keys.append(region == "TW" || region == "HK" || region == "MO" ? "zh-Hant" : "zh-Hans")
        }
        keys.append(language)
        keys.append("en")
        return keys
    }

    public var localizedExerciseCount: Int { max(names.count, tables.values.map(\.count).max() ?? 0) }

    private static func sidecarData() -> Data {
        guard let url = Bundle.module.url(forResource: "exercise-names.i18n", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return Data() }
        return data
    }
}

extension String {
    var normalizedExerciseName: String {
        lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}

public extension String {
    /// Presentation only: canonical names remain unchanged in persistence,
    /// matching, exports and coaching identities.
    var localizedExerciseName: String {
        ExerciseNameLocalizer.shared.localizedName(for: self)
    }
}
