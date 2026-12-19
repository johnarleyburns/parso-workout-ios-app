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
        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        // Field test 2026-12-18: Home Today restores the history-based Coach
        // says panel above the Recommended for You hero.
        #expect(home.contains("coachSaysPanel"))
        #expect(home.contains("HomeCoachSaysCard("))
        #expect(home.contains("homeCoachPresentation"))
        #expect(!home.contains("CoachSaysContexts.observations"))
        #expect(home.contains("homeWeeklyCoachHistory"))
        #expect(!home.contains("sessionsRemaining"))
        // Field test 2026-12-05: Workout Plan and the live Workout page no
        // longer calculate or show Coach says.
        let planHeader = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
        #expect(!planHeader.contains("CoachSays"))
        let liveRendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(!liveRendering.contains("LiveCoachLine"))
        #expect(try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
            .contains("CoachSaysContexts.summary(data, unit: settings.unit)"))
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
        #expect(view.contains("lineLimit(CoachSaysPreviewMetrics.lineLimit)"))
        #expect(view.contains(".cadenceFont(.body)"))
        #expect(!view.contains("CadenceType.title"))
        #expect(view.contains("Text(\"Coach says\")"))
        #expect(!view.contains("quote.bubble"))
        #expect(view.contains(".cadenceFont(.bodySemibold)"))
        #expect(view.contains(".padding(.bottom, 8)"))
        #expect(!view.contains(".secondary"))
        #expect(view.contains("CoachSaysDetailSheet"))
        #expect(view.contains("Coach currently unavailable. Try again later."))
        let generator = try source("Cadence/Cadence/Features/Shared/CoachSaysGenerator.swift")
        #expect(generator.contains("FoundationModels"))
        #expect(generator.contains("SystemLanguageModel.default.availability"))
        #expect(generator.contains("generationTimeout"))
        #expect(generator.contains("withCheckedContinuation"))
        #expect(generator.contains("CoachSaysTimeoutRace"))
        #expect(generator.contains("withTaskCancellationHandler"))
        #expect(generator.contains("work.cancel()"))
        #expect(generator.contains("prewarm()"))
        #expect(!generator.contains("URLSession"))
        let settings = try source("Cadence/Cadence/Features/Settings/SettingsView.swift")
        #expect(settings.contains("settings.coachSaysEnabled"))
        #expect(settings.contains("on-device Foundation Models"))

        let contexts = try source("Cadence/Cadence/Features/Shared/CoachSaysContexts.swift")
        #expect(!contexts.contains("static func plan("))
        #expect(contexts.contains("static func observations"))
        #expect(contexts.contains("Observation —"))
        #expect(!contexts.contains("Sessions remaining"))
        #expect(!contexts.contains("Training days left"))
        #expect(contexts.contains("Heaviest set"))
        #expect(contexts.contains("Status: the workout is finished"))
        #expect(contexts.contains("cacheKeyUsesFacts: false"))
        #expect(!contexts.contains("fallback:"))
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

    @Test func homeAndProgressCacheDailyAndWaitForTheirData() throws {
        let home = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        // Home Today and Progress both keep a daily-cached Coach says surface.
        #expect(home.contains("coachSaysPanel"))
        #expect(home.contains("HomeCoachSaysCard("))
        #expect(home.contains("homeCoachPresentation"))
        #expect(home.contains("homeWeeklyCoachHistory"))
        let card = try source("Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift")
        #expect(card.contains("HomeCoachWeatherDisplay"))
        #expect(card.contains("home.coachSays"))
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(
            atPath: root.appendingPathComponent(
                "Cadence/Cadence/Features/Home/HomeCoachSaysHistory.swift").path))
        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
            + (try source("Cadence/Cadence/Features/Progress/ProgressView+WeeklyProgress.swift"))
        #expect(progress.contains("CoachSaysView(context: progressCoachSaysContext"))
        #expect(progress.contains("cachePolicy: .daily"))
        #expect(progress.contains(".padding(.top, 20)"))
        let progressContext = try source("Cadence/Cadence/Features/Progress/ProgressCoachSays.swift")
        #expect(progressContext.contains("CoachSaysContexts.progress"))
    }

    @Test func summaryStillUsesTheCompletedWorkoutSurfaceCopy() throws {
        let contexts = try source("Cadence/Cadence/Features/Shared/CoachSaysContexts.swift")
        #expect(contexts.contains("Status: the workout is finished"))
        #expect(contexts.contains("Do not give next-set or next-phase instructions"))
        let view = try source("Cadence/Cadence/Features/Shared/CoachSaysView.swift")
        #expect(view.contains("textKey"))
        #expect(view.contains("CoachSaysCache.text"))
        #expect(view.contains("CoachSaysCache.store"))
    }

    @Test func workoutPlanAndLiveWorkoutDroppedTheirCoachCalculators() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        #expect(!FileManager.default.fileExists(
            atPath: root.appendingPathComponent(
                "Cadence/Cadence/Features/Train/SessionCoachSays.swift").path))
        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(!rendering.contains("LiveCoachLine"))
        #expect(!rendering.contains("CoachSaysGenerator.prewarm()"))
        let planHeader = try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
        #expect(!planHeader.contains("CoachSays"))
    }

    @Test func coachSaysStatusIsLocalOnlyAndReportsTheRealReason() throws {
        let advanced = try source("Cadence/Cadence/Features/Settings/SettingsAdvancedView.swift")
        #expect(advanced.contains("CoachSaysStatusView()"))
        #expect(advanced.contains("settings.coach.status"))
        let status = try source("Cadence/Cadence/Features/Shared/CoachSaysStatusView.swift")
        #expect(status.contains("CoachSaysDiagnostics.shared"))
        #expect(status.contains("coachSays.status.availability"))
        #expect(status.contains("coachSays.status.last"))
        #expect(status.contains("nothing is sent to a developer server"))
        let generator = try source("Cadence/Cadence/Features/Shared/CoachSaysGenerator.swift")
        #expect(generator.contains("CoachSaysDiagnostics"))
        #expect(generator.contains("availabilityDescription"))
        #expect(!generator.contains("print("))
        #expect(!generator.contains("Logger("))
    }

    @Test func setEditorAndToolbarDoNotBlockOrAnimateEverySecond() throws {
        let defaults = try source("Cadence/Cadence/Features/Train/SessionView+SetDefaults.swift")
        let editorStart = defaults.range(of: "func performerDefaults")!.lowerBound
        let editorChunk = String(defaults[editorStart...].prefix(2_000))
        #expect(!editorChunk.contains("WorkoutRepository.lastTimeSets"),
                "Opening the set editor must not synchronously scan workout history")
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(actions.contains("ToolbarItem(placement: .topBarTrailing)"))
        #expect(!actions.contains("ToolbarItemGroup(placement: .topBarTrailing)"))
        #expect(actions.contains(".transaction { $0.animation = nil }"))
        let homeScroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(homeScroll.contains(".cadenceFont(.captionSemibold)"))
    }
}
