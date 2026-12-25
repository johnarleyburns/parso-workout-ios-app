import Foundation

/// The website page that matches the app's language. The folders are the ones in
/// languages.json, which a guard and a test hold this list to.
public enum MarketingSite {
    public static let base = "https://johnarleyburns.github.io/parso-workout-ios-app/"

    static let folders = ["en": "", "en-GB": "en-gb", "de": "de", "es": "es", "fr": "fr", "nl": "nl",
                          "pt-BR": "pt-br", "zh-Hans": "zh-hans", "zh-Hant": "zh-hant"]

    /// `language` is what the app is running in, such as "pt-BR".
    public static func home(for language: String?) -> URL {
        let folder = folders[language ?? "en"] ?? ""
        return URL(string: folder.isEmpty ? base : base + folder + "/")!
    }
}
