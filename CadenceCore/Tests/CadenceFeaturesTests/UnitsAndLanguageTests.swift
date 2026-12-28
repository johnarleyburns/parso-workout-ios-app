import CadenceCore
import CadenceWorkoutFeatures
import Foundation
import Testing

/// Field test 2026-12-28: a walk showed meters on the Watch and miles on the iPhone.
@MainActor
struct UnitsAndLanguageTests {
    private func defaults() -> UserDefaults { UserDefaults(suiteName: "units-\(UUID().uuidString)")! }
    private var root: URL {
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
    }

    @Test func theWatchIsSentEverySettingItShows() {
        let settings = AppSettings(storage: defaults())
        settings.unit = .pounds
        settings.distanceUnit = .miles
        settings.restSeconds = 75
        let watch = WatchSync.Preferences().applying(
            context: WatchSync.Preferences.contextDict(settings.watchPreferences))
        #expect(watch.unit == .pounds)
        #expect(watch.distanceUnit == .miles)
        #expect(watch.restSeconds == 75)
    }

    @Test func thePhoneSendsThoseSettingsAndSendsThemAgainWhenTheUnitChanges() throws {
        let app = root.appending(path: "Cadence/Cadence/App")
        let model = try String(contentsOf: app.appending(path: "AppModel.swift"), encoding: .utf8)
        #expect(model.contains("let basePreferences = settings.watchPreferences"))
        let tabs = try String(contentsOf: app.appending(path: "RootTabView.swift"), encoding: .utf8)
        #expect(tabs.contains(".onChange(of: settings.distanceUnit) { _, _ in model.pushSettingsContext() }"))
    }

    @Test func aNewInstallStartsInTheUnitsOfItsRegion() {
        let us = defaults()
        #expect(RegionalUnits.seedIfNeeded(us, locale: Locale(identifier: "en_US")))
        #expect(us.string(forKey: SettingsKey.unit) == "pounds")
        #expect(us.string(forKey: SettingsKey.distanceUnit) == "miles")
        let germany = defaults()
        RegionalUnits.seedIfNeeded(germany, locale: Locale(identifier: "de_DE"))
        #expect(germany.string(forKey: SettingsKey.unit) == "kilograms")
        #expect(germany.string(forKey: SettingsKey.distanceUnit) == "kilometers")
    }

    @Test func aChosenUnitAndAnInstallAlreadyInUseAreLeftAlone() {
        let chosen = defaults()
        chosen.set("kilograms", forKey: SettingsKey.unit)
        RegionalUnits.seedIfNeeded(chosen, locale: Locale(identifier: "en_US"))
        #expect(chosen.string(forKey: SettingsKey.unit) == "kilograms")
        // The distance unit is stored at the first launch, so this app was used in kilograms.
        let inUse = defaults()
        inUse.set("miles", forKey: SettingsKey.distanceUnit)
        #expect(!RegionalUnits.seedIfNeeded(inUse, locale: Locale(identifier: "en_US")))
        #expect(inUse.string(forKey: SettingsKey.unit) == nil)
    }

    @Test(arguments: [("zh_CN", "zh-Hans"), ("zh_TW", "zh-Hant"), ("zh_HK", "zh-Hant"), ("zh", "zh-Hans"),
                      ("zh-Hant_TW", "zh-Hant"), ("pt_BR", "pt-BR")])
    func chineseYogaNamesAreFoundWithoutAScript(requested: String, expected: String) {
        #expect(YogaLocale.resolve(requested, available: ["en", "zh-Hans", "zh-Hant", "pt-BR"]) == expected)
    }

    @Test func theSourceOfARunIsSpelledTheWayAppleSpellsIt() {
        #expect(CardioSource.iphone.displayName == "iPhone")
        #expect(CardioSource.watch.displayName == "Watch")
    }

    @Test func platesAndDoneAreTranslatedForWhatTheyMean() throws {
        let data = try Data(contentsOf: root.appending(path: "Cadence/Cadence/Localizable.xcstrings"))
        let catalog = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])
        func value(_ key: String, _ language: String) -> String? {
            let entry = (strings[key] as? [String: Any])?["localizations"] as? [String: Any]
            return ((entry?[language] as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String
        }
        #expect(value("Plates", "de") == "Scheiben")
        #expect(value("Plates, each side", "de") == "Scheiben, je Seite")
        for language in ["es", "fr", "pt-BR"] {
            let done = try #require(value("racePlan.sessionsDone", language))
            #expect(done != "OK")
        }
    }
}
