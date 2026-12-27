import Foundation
import Testing

/// Structural guardrails for App Store submission. These are deliberately
/// source/plist checks: the shipping build must stay local-only (no health data
/// in iCloud), declare the required-reason APIs it actually uses, and keep its
/// permission copy accurate.
struct AppStoreSubmissionReadinessTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    /// The 1184 recovery build temporarily restores a read-only iCloud import
    /// path. Every other build must stay local-only.
    private var isRecoveryBuild: Bool {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return FileManager.default.fileExists(atPath: root.appendingPathComponent("CLOUDKIT_RECOVERY_BUILD").path)
    }

    @Test func phoneStoreIsLocalOnlyAndHasNoICloudEntitlement() throws {
        let app = try source("Cadence/Cadence/CadenceApp.swift")
        #expect(app.contains("makeApplicationModelContainer()"))
        if !isRecoveryBuild {
            #expect(!app.contains("import CloudKit"))
            #expect(!app.contains("CKContainer"))
            #expect(!app.contains("cloudKitDatabase"))
        }

        for entitlement in ["Cadence/Cadence/Cadence.entitlements",
                            "Cadence/Cadence/Cadence.Release.entitlements",
                            "Cadence/Cadence/Cadence.Debug.entitlements"] {
            let text = try source(entitlement)
            if !isRecoveryBuild {
                #expect(!text.contains("com.apple.developer.icloud"), "\(entitlement) still grants iCloud")
            }
            #expect(text.contains("com.apple.developer.healthkit"), "\(entitlement) lost HealthKit")
        }

        let settings = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(!settings.contains("CloudKit"))
        #expect(!settings.contains("iCloud"))
        let transparency = try source("Cadence/Cadence/Features/Settings/TransparencyCenterView.swift")
        #expect(!transparency.contains("CloudKit"))
        #expect(!transparency.contains("iCloud"))
        if !isRecoveryBuild {
            let backup = try source("Cadence/Cadence/Features/Settings/BackupRestoreCenterView.swift")
            #expect(!backup.contains("CloudKit"))
            #expect(!backup.contains("iCloud"))
        }
        let about = try source("Cadence/Cadence/Features/Settings/AboutView.swift")
        #expect(!about.contains("CloudKit"))
        #expect(!about.contains("iCloud"))
    }

    @Test func privacyManifestsDeclareEveryRequiredReasonAPI() throws {
        let phone = try source("Cadence/Cadence/PrivacyInfo.xcprivacy")
        let watch = try source("Cadence/Cadence Watch App Watch App/PrivacyInfo.xcprivacy")
        let widgets = try source("CadenceWidgets/PrivacyInfo.xcprivacy")
        let watchWidgets = try source("CadenceWatchWidgets/PrivacyInfo.xcprivacy")

        // Standard defaults (CA92.1) and the app-group suite used for
        // widget/Watch snapshots (1C8F.1) are both accessed by every bundle.
        for (name, manifest) in [
            ("phone", phone),
            ("watch", watch),
            ("widgets", widgets),
            ("watch widgets", watchWidgets),
        ] {
            #expect(manifest.contains("NSPrivacyAccessedAPICategoryUserDefaults"), "\(name)")
            #expect(manifest.contains("CA92.1"), "\(name)")
            #expect(manifest.contains("1C8F.1"), "\(name)")
            #expect(manifest.contains("<key>NSPrivacyTracking</key>\n\t<false/>"), "\(name)")
        }

        // StoreRecovery reads modification dates inside the app's own
        // container (C617.1), while JSON/FIT imports read the size of files
        // the user picked in a document picker (3B52.1).
        let recovery = try source("CadenceCore/Sources/CadenceCore/StoreRecovery.swift")
        #expect(recovery.contains("attributesOfItem(atPath:"))
        let export = try source("Cadence/Cadence/Features/Settings/ExportView.swift")
        #expect(export.contains("resourceValues(forKeys: [.fileSizeKey])"))
        #expect(export.contains("startAccessingSecurityScopedResource()"))
        let garminImport = try source("Cadence/Cadence/Features/Settings/GarminFITViews.swift")
        #expect(garminImport.contains("resourceValues(forKeys: [.fileSizeKey])"))
        #expect(garminImport.contains("startAccessingSecurityScopedResource()"))
        #expect(phone.contains("NSPrivacyAccessedAPICategoryFileTimestamp"))
        #expect(phone.contains("C617.1"))
        #expect(phone.contains("3B52.1"))
        #expect(!phone.contains("NSPrivacyAccessedAPICategoryDiskSpace"))

        // The Watch relay schedule uses ProcessInfo.systemUptime (35F9.1).
        #expect(watch.contains("NSPrivacyAccessedAPICategorySystemBootTime"))
        #expect(watch.contains("35F9.1"))
    }

    @Test func systemPermissionsAndCatalogsCoverEveryShippedAPI() throws {
        let phonePlist = try source("Cadence/Cadence/Info.plist")
        // Rest-complete system alarms were removed: no AlarmKit permission or
        // source references may remain.
        #expect(!phonePlist.contains("NSAlarmKitUsageDescription"))
        #expect(phonePlist.contains("<key>NSBluetoothAlwaysUsageDescription</key>"))

        // The file the Watch target builds with. Its namesake in the source folder ships nowhere.
        #expect(try source("Cadence/Cadence.xcodeproj/project.pbxproj")
            .contains("INFOPLIST_FILE = \"Cadence-Watch-App-Watch-App-Info.plist\";"))
        let watchPlist = try source("Cadence/Cadence-Watch-App-Watch-App-Info.plist")
        #expect(watchPlist.contains("<key>NSBluetoothAlwaysUsageDescription</key>"))
        #expect(!watchPlist.contains("remote-notification"))

        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(
            "Cadence/Cadence/Features/Train/RestAlarmCoordinator.swift").path))
        let restSync = try source("Cadence/Cadence/Features/Train/SessionView+SetActions.swift")
        #expect(!restSync.contains("RestAlarmCoordinator"))
        #expect(!restSync.contains("AlarmKit"))
        let appSources = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
            + (try source("Cadence/Cadence/App/RootTabView.swift"))
            + (try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift"))
        #expect(!appSources.contains("RestAlarmCoordinator"))
        #expect(!appSources.contains("AlarmKit"))
        let watchBLE = try source("Cadence/Cadence Watch App Watch App/WatchHeartRateBLE.swift")
        #expect(watchBLE.contains("CBCentralManager"))

        let expectedLocales = Set(["en", "en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"])
        let phoneStrings = try stringsCatalog("Cadence/Cadence/InfoPlist.xcstrings")
        let watchStrings = try stringsCatalog("Cadence/Cadence Watch App Watch App/InfoPlist.xcstrings")
        #expect(phoneStrings["NSAlarmKitUsageDescription"] == nil)

        for (catalog, key) in [
            (phoneStrings, "NSBluetoothAlwaysUsageDescription"),
            (watchStrings, "NSBluetoothAlwaysUsageDescription"),
        ] {
            let entry = try #require(catalog[key] as? [String: Any], "\(key)")
            let localizations = try #require(entry["localizations"] as? [String: Any], "\(key)")
            #expect(Set(localizations.keys) == expectedLocales, "\(key)")
            for locale in expectedLocales {
                let unit = try #require(localizations[locale] as? [String: Any], "\(key) \(locale)")
                let stringUnit = try #require(unit["stringUnit"] as? [String: Any], "\(key) \(locale)")
                let value = (stringUnit["value"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                #expect(!value.isEmpty, "\(key) \(locale)")
            }
        }

        // Speech synthesis needs no microphone/speech-recognition permission;
        // stale unused prompt keys must not remain in the catalogs.
        #expect(phoneStrings["NSMicrophoneUsageDescription"] == nil)
        #expect(phoneStrings["NSSpeechRecognitionUsageDescription"] == nil)
        #expect(watchStrings["NSMicrophoneUsageDescription"] == nil)
    }

    @Test func releaseSafetyScriptCoversAllShippedBundlesAndPermissions() throws {
        let script = try source("scripts/check-release-safety.sh")
        for path in [
            "Cadence/Cadence/Info.plist",
            "Cadence/Cadence/PrivacyInfo.xcprivacy",
            "Cadence/Cadence Watch App Watch App/Cadence-Watch-App-Watch-App-Info.plist",
            "Cadence/Cadence Watch App Watch App/PrivacyInfo.xcprivacy",
            "CadenceWidgets/Info.plist",
            "CadenceWidgets/PrivacyInfo.xcprivacy",
            "CadenceWatchWidgets/Info.plist",
            "CadenceWatchWidgets/PrivacyInfo.xcprivacy",
        ] {
            #expect(script.contains(path), "\(path)")
        }
        #expect(script.contains("unused AlarmKit permission remains declared"))
        #expect(script.contains("C617.1"))
        #expect(script.contains("3B52.1"))
        #expect(script.contains("1C8F.1"))
    }

    private func stringsCatalog(_ relativePath: String) throws -> [String: Any] {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent(relativePath))
        let catalog = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(catalog["strings"] as? [String: Any])
    }

    /// Guideline 5.2.5: Apple's weather needs its mark and the link to the sources beside it.
    @Test func weatherCarriesApplesMarkAndLink() throws {
        #expect(try source("Cadence/Cadence/Features/Home/HomeView+WeatherDate.swift").contains("HomeWeatherCredit()"))
        let credit = try source("Cadence/Cadence/Features/Home/HomeWeatherCredit.swift")
        #expect(credit.contains("\\u{F8FF} Weather"))
        #expect(credit.contains("legalPageURL"))
    }

    @Test func outdoorWorkoutLocationHasABackgroundPurposeString() throws {
        let plist = try source("Cadence/Cadence/Info.plist")
        #expect(plist.contains("NSLocationAlwaysAndWhenInUseUsageDescription"))
        #expect(!plist.contains("remote-notification"))

        let tracker = try source("Cadence/Cadence/Services/LocationTracker.swift")
        #expect(tracker.contains("requestAlwaysAuthorization()"))
        #expect(tracker.contains("allowsBackgroundLocationUpdates = true"))
    }

    @Test func equipmentRestrictionsAreReachableAndBackedUp() throws {
        for (surface, identifier) in [
            ("Cadence/Cadence/Features/Settings/SettingsView.swift", "settings.equipmentRestrictions"),
            ("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Overflow.swift", "editor.restrictEquipment"),
            ("Cadence/Cadence/Features/Train/WorkoutOptionsSheet.swift", "session.restrictEquipment"),
            ("Cadence/Cadence/Features/Train/ExercisePickerView+Controls.swift", "picker.restrictEquipment"),
        ] {
            let text = try source(surface)
            #expect(text.contains("Restrict Equipment"), "\(surface)")
            #expect(text.contains(identifier), "\(surface)")
        }

        let settings = try source("CadenceCore/Sources/CadenceWorkoutFeatures/AppSettings.swift")
        #expect(settings.contains("excludedEquipmentIDs"))
        #expect(settings.contains("resetEquipmentRestrictions"))
        let export = try source("CadenceCore/Sources/CadenceCore/DataExport.swift")
        #expect(export.contains("excludedEquipmentIDs"))
    }

    @Test func equipmentRestrictionCopyIsLocalizedAndAccessible() throws {
        let view = try source("Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift")
        #expect(view.contains("UIAccessibility.post"))
        #expect(view.contains("allowsHitTesting(false)"))
        #expect(view.contains(".accessibilityLabel(item.label())"))
        #expect(view.contains("ContentUnavailableView.search"))
        #expect(view.contains("equipment restrictions will apply for regenerating or adding exercises for this workout"))

        let catalogPath = "Cadence/Cadence/Localizable.xcstrings"
        let catalogData = try Data(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(catalogPath))
        let catalog = try #require(JSONSerialization.jsonObject(with: catalogData) as? [String: Any])
        let strings = try #require(catalog["strings"] as? [String: Any])
        let expectedLocales = Set(["en-GB", "de", "es", "fr", "nl", "pt-BR", "zh-Hans", "zh-Hant"])
        for key in [
            "Restrict Equipment",
            "Available equipment",
            "Reset to all equipment",
            "Search equipment",
            "Choose what is available when Cladiron suggests workouts, adds exercises, and searches Find.",
            "Checked equipment is available when Cladiron suggests workouts, regenerates this workout, adds exercises, and searches Find. Uncheck anything you won't have — for example a hotel gym with dumbbells and a bench.",
            "equipment restrictions will apply for regenerating or adding exercises for this workout",
            "Clear all equipment",
            "1 exercise",
            "%lld exercises",
            "Exercises in the catalog using %@",
            "No exercises use this equipment",
            "How to do %@",
            "Show Supporter badge",
            "Display the Supporter heart on Today.",
        ] {
            let entry = try #require(strings[key] as? [String: Any], "\(key)")
            let localizations = try #require(entry["localizations"] as? [String: Any], "\(key)")
            #expect(Set(localizations.keys) == expectedLocales, "\(key)")
        }
    }

    @Test func equipmentInfoBadgeAndCoachSaysRemovalAreGuarded() throws {
        let equipment = try source("Cadence/Cadence/Features/Settings/EquipmentRestrictionsView.swift")
        #expect(equipment.contains("EquipmentRestrictionInfoSheet"))
        #expect(equipment.contains("chevron.backward"))
        #expect(equipment.contains("EquipmentCatalog.exerciseCount"))
        #expect(equipment.contains("settings.clearEquipmentRestrictions()"))

        let settings = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(settings.contains("settings.showSupporterBadge"))
        #expect(!settings.contains("coachSaysEnabled"))
        #expect(!settings.contains("Foundation Models"))

        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        for removed in [
            "Cadence/Cadence/Features/Shared/CoachSaysView.swift",
            "Cadence/Cadence/Features/Shared/CoachSaysGenerator.swift",
            "Cadence/Cadence/Features/Shared/CoachSaysContexts.swift",
            "Cadence/Cadence/Features/Shared/TypewriterText.swift",
            "Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift",
            "Cadence/Cadence/Features/Shared/LiveCoachLine.swift",
            "CadenceCore/Sources/CadenceCore/CoachSays.swift",
            "CadenceCore/Sources/CadenceCore/LiveInsight.swift"
        ] {
            #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(removed).path))
        }
    }

    @Test func storeCopyAndPrivacyPolicyDescribeEquipmentRestrictions() throws {
        let metadata = try source("docs/app-store/metadata.md")
        #expect(metadata.contains("Restrict Equipment"))
        #expect(metadata.contains("hotel rooms and apartment gyms"))
        let privacy = try source("docs/privacy.html")
        #expect(privacy.contains("equipment-availability choices"))
        #expect(privacy.contains("November 30, 2026"))
    }

    @Test func storeCopyNoLongerAdvertisesICloudOrMotion() throws {
        let metadata = try source("docs/app-store/metadata.md")
        #expect(!metadata.contains("private iCloud"))
        #expect(!metadata.contains("iCloud backup"))
        #expect(!metadata.contains("Motion data"))
        let readme = try source("README.md")
        #expect(!readme.contains("syncs live across your iPhone and Apple Watch"))
    }
}
