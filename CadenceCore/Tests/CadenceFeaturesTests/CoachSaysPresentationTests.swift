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
            .contains("CoachSaysView(context: weeklyCoachSaysContext"))
        #expect(try source("Cadence/Cadence/Features/Home/WorkoutPlanEditor+Header.swift")
            .contains("CoachSaysContexts.plan(plan, unit: settings.unit)"))
        #expect(try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
            .contains("LiveCoachLine(input: liveStrengthCoachSaysInput)"))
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
        #expect(view.contains(".font(.subheadline)"))
        #expect(!view.contains(".font(.body)"))
        #expect(view.contains("Text(\"Coach says\")"))
        #expect(!view.contains("quote.bubble"))
        #expect(view.contains(".font(.headline)"))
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
        #expect(contexts.contains("Why this whole workout"))
        #expect(contexts.contains("Heaviest set"))
        #expect(contexts.contains("Muscle groups behind the 12-set weekly target"))
        #expect(contexts.contains("Status: the workout is finished"))
        #expect(contexts.contains("cacheKeyUsesFacts: false"))
        #expect(!contexts.contains("fallback:"))
        let live = try source("Cadence/Cadence/Features/Shared/LiveCoachLine.swift")
        #expect(live.contains("LiveInsightEngine.candidates"))
        #expect(live.contains("CoachSaysGenerator.phrase"))
        #expect(live.contains("CoachSourcesLink"))
        #expect(live.contains("if settings.coachSaysEnabled"))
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
        #expect(home.contains("cachePolicy: .daily"))
        #expect(home.contains("isReady: coachSaysHistoryLoaded"))
        let history = try source("Cadence/Cadence/Features/Home/HomeCoachSaysHistory.swift")
        #expect(history.contains("12 * 7 * 86_400"))
        #expect(history.contains("lastWeekPRs"))
        #expect(history.contains("PRTimeline.events"))
        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(progress.contains("CoachSaysView(context: progressCoachSaysContext"))
        #expect(progress.contains("cachePolicy: .daily"))
        #expect(progress.contains(".padding(.top, 20)"))
        let progressContext = try source("Cadence/Cadence/Features/Progress/ProgressCoachSays.swift")
        #expect(progressContext.contains("CoachSaysContexts.progress"))
    }

    @Test func liveWorkoutAndSummaryDoNotReuseStaleOrWrongSurfaceCopy() throws {
        let contexts = try source("Cadence/Cadence/Features/Shared/CoachSaysContexts.swift")
        #expect(contexts.contains("Status: the workout is finished"))
        #expect(contexts.contains("Do not give next-set or next-phase instructions"))
        let live = try source("Cadence/Cadence/Features/Shared/LiveCoachLine.swift")
        #expect(live.contains("LiveInsightEngine.candidates"))
        #expect(live.contains("inputKey"))
        let input = try source("Cadence/Cadence/Features/Train/SessionCoachSays.swift")
        #expect(input.contains("LiveInsightInputBuilder.make("))
        #expect(input.contains("liveVolumeState.weekly"))
        #expect(!input.contains("WorkoutRepository"))
        let view = try source("Cadence/Cadence/Features/Shared/CoachSaysView.swift")
        #expect(view.contains("textKey"))
        #expect(view.contains("CoachSaysCache.text"))
        #expect(view.contains("CoachSaysCache.store"))
    }

    @Test func liveCoachLineIsAlwaysGroundedAndCitesItsTopic() throws {
        let live = try source("Cadence/Cadence/Features/Shared/LiveCoachLine.swift")
        #expect(live.contains("if settings.coachSaysEnabled"))
        #expect(live.contains("LiveInsightEngine.candidates"))
        #expect(live.contains("CoachSaysGenerator.phrase"))
        #expect(live.contains("CoachTextGuard") == false)
        #expect(live.contains("CoachSourcesLink"))
        #expect(live.contains("coachSays.text"))
        #expect(!live.contains("coachSays.unavailable"))
        #expect(!live.contains("ProgressView"))

        let input = try source("Cadence/Cadence/Features/Train/SessionCoachSays.swift")
        #expect(input.contains("LiveInsightInputBuilder.make("))
        #expect(input.contains("owner?.lastTimeSets"))
        #expect(input.contains("owner?.priorSamples"))
        #expect(input.contains("liveVolumeState.weekly"))
        #expect(input.contains("weeklyWorkoutCount"))
        #expect(input.contains("guard !isManualLog"))
        #expect(input.contains("?? \"Workout\""))
        #expect(input.contains("$0.isOwnerSet && !$0.isWarmup"))
        #expect(!input.contains("WorkoutRepository"))

        let rendering = try source("Cadence/Cadence/Features/Train/SessionView+Rendering.swift")
        #expect(rendering.contains("LiveCoachLine(input: liveStrengthCoachSaysInput)"))
        #expect(rendering.contains("CoachSaysGenerator.prewarm()"))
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
        #expect(homeScroll.contains(".font(.caption.weight(.semibold))"))
    }
}
