import Foundation
import Testing

/// Owner request: the Settings root was too crowded, the strength Workout
/// Settings screen no longer needs its HR toggle (strength has a dedicated HR
/// screen), and deleting a training partner must ask "are you sure?".
struct SettingsSurfaceGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func lowFrequencySettingsMoveBehindOneAdvancedScreen() throws {
        let root = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        let advanced = try source("Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift")

        #expect(root.contains("SettingsAdvancedView()"))
        #expect(root.contains("settings.advanced"))
        #expect(root.contains("settings.section.advanced"))

        for identifier in [
            "settings.section.health", "settings.section.watch", "settings.section.coach",
            "settings.section.exercises", "settings.section.data", "settings.unit",
            "settings.workoutPreferences", "settings.hrm",
        ] {
            #expect(!root.contains(identifier), "\(identifier) must move off the Settings root")
            #expect(advanced.contains(identifier), "\(identifier) must remain reachable in Advanced")
        }
        for title in ["Workout Preferences", "Health & Sensors", "Watch Sync",
                      "Coach, Science & Rationale", "Exercises & Exclusions", "Data & Backup"] {
            #expect(advanced.contains(title), "\(title) must remain in Advanced Settings")
        }
    }

    @Test func trainingPartnerDeleteRequiresConfirmation() throws {
        let partners = try source(
            "Cadence/Cadence/Features/Settings/TrainingPartnersSettingsSection.swift")
        #expect(partners.contains("partnerPendingDeletion"))
        #expect(partners.contains("showDeleteConfirmation"))
        #expect(partners.contains("Delete training partner?"))
        #expect(partners.contains("settings.partner.deleteConfirm"))
        #expect(partners.contains("Are you sure"))
        #expect(partners.contains("archive(partner)"))
        // The trash button only opens the confirmation; it must not archive inline.
        let deleteButton = try #require(partners.range(of: "settings.partner.delete."))
        let archiveCall = try #require(partners.range(of: "archive(partner)"))
        #expect(deleteButton.lowerBound < archiveCall.lowerBound)
    }

    @Test func strengthWorkoutSettingsDropsTheObsoleteHRToggle() throws {
        let sheet = try source("Cadence/Cadence/Features/Home/WorkoutSettingsSheet.swift")
        #expect(!sheet.contains("Use HR monitoring"))
        #expect(!sheet.contains("editor.hrToggle"))
        #expect(!sheet.contains("useHR"))

        let session = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(!session.contains("useHR:"))

        // Heart rate is on the start page itself, not in Options.
        let cardio = try source("Cadence/Cadence/Features/Cardio/CardioGoalSheet.swift")
        #expect(!cardio.contains("Use HR monitoring"))
        #expect(cardio.contains("HeartRateStartSection("))
    }
}
