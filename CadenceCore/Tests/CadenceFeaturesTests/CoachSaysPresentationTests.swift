import Foundation
import Testing

/// Structural contracts for the phone/iPad-only Coach says surfaces and the
/// typewriter reveal. Rendered behavior is covered by the device checklist.
struct CoachSaysPresentationTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    @Test func coachSaysAppearsOnEveryRequestedPhoneSurface() throws {
        #expect(try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
            .contains("CoachSaysView(context: weeklyCoachSaysContext)"))
        #expect(try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
            .contains("CoachSaysContexts.plan(plan)"))
        #expect(try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
            .contains("CoachSaysView(context: liveStrengthCoachSaysContext)"))
        #expect(try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
            .contains("CoachSaysContexts.summary(data)"))
        for path in [
            "Cadence/Cadence/Features/Cardio/RecordCardioView.swift",
            "Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift",
            "Cadence/Cadence/Features/Intervals/IntervalView.swift",
            "Cadence/Cadence/Features/Cardio/SwimRecordView.swift",
        ] {
            #expect(try source(path).contains("CoachSaysView"), "\(path)")
        }
    }

    @Test func coachSaysIsGatedAndUsesOnlyOnDeviceFoundationModels() throws {
        let view = try source("Cadence/Cadence/Features/Shared/CoachSaysView.swift")
        #expect(view.contains("if settings.coachSaysEnabled"))
        #expect(view.contains("@autoclosure"))
        #expect(view.contains("contextProvider()"))
        #expect(view.contains("lineLimit(2)"))
        let generator = try source("Cadence/Cadence/Features/Shared/CoachSaysGenerator.swift")
        #expect(generator.contains("FoundationModels"))
        #expect(generator.contains("SystemLanguageModel.default.availability"))
        #expect(!generator.contains("URLSession"))
        let settings = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(settings.contains("settings.coachSaysEnabled"))
        #expect(settings.contains("on-device Foundation Models"))
    }

    private func watchSourceText() throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Cadence/Cadence Watch App Watch App")
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: nil) else { return "" }
        var text = ""
        for case let url as URL in enumerator where url.pathExtension == "swift" {
            text += try String(contentsOf: url, encoding: .utf8)
        }
        return text
    }

    @Test func typewriterRespectsAccessibilityAndLivesOnlyOnPhone() throws {
        let typewriter = try source("Cadence/Cadence/Features/Shared/TypewriterText.swift")
        #expect(typewriter.contains("accessibilityReduceMotion"))
        #expect(typewriter.contains("accessibilityVoiceOverEnabled"))
        #expect(typewriter.contains("accessibilityLabel(text)"))
        #expect(!(try watchSourceText()).localizedCaseInsensitiveContains("CoachSays"))
    }
}
