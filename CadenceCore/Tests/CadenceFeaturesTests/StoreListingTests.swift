import Foundation
import Testing

/// The App Store listing after the marketing review of 2026-12-28.
@Suite struct StoreListingTests {
    private let pictures = ["home", "workout", "science", "run", "muscles", "race", "yoga", "privacy"]

    @Test func everyStorePictureIsCapturedCaptionedAndUploadedInOrder() throws {
        let screens = try text("Cadence/Cadence/App/PhoneStorePictures.swift")
        #expect(screens.hasPrefix("#if DEBUG"))
        #expect(screens.contains("case " + pictures.joined(separator: ", ")))
        #expect(try text("scripts/generate-ipad-screenshots.sh")
            .contains("for name in \(pictures.joined(separator: " ")); do"))
        let upload = try text("scripts/app_store_listing.rb")
        for device in ["iphone", "ipad"] {
            let files = pictures.enumerated().map { "    \(device)-store-0\($0.offset + 1)-\($0.element).png" }
            #expect(upload.contains(files.joined(separator: "\n")))
        }
    }

    /// Apple matches the name, subtitle and keywords together, so a word used twice is wasted.
    @Test func noStoreKeywordRepeatsTheNameOrSubtitle() throws {
        for locale in ["en-US", "en-GB", "de-DE", "es-ES", "fr-FR", "nl-NL", "pt-BR"] {
            let data = Data(try text("marketing/\(locale).json").utf8)
            let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let name = try #require(json["name"] as? String), subtitle = try #require(json["subtitle"] as? String)
            let used = Set("\(name) \(subtitle)".lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted))
            let keywords = try #require(json["keywords"] as? String).lowercased().split(separator: ",").map(String.init)
            #expect(Set(keywords).count == keywords.count, "\(locale)")
            #expect(used.isDisjoint(with: keywords), "\(locale)")
            #expect(name.hasPrefix("Cladiron: "), "\(locale)")
        }
    }

    private func text(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
}
