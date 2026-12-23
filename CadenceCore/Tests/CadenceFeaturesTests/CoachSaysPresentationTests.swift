import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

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
        #expect(liveRendering.contains("CoachSaysView(context: activeStrengthCoachSaysContext)"))
        let liveCoach = try source("Cadence/Cadence/Features/Train/SessionView+StrengthCoachSays.swift")
        #expect(liveCoach.contains("CoachSaysContexts.strength"))
        #expect(liveCoach.contains("refreshKey"))
        let legacySummary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        let strengthSummary = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Redesign.swift")
        let cardioSummary = try source("Cadence/Cadence/Features/Workout/CardioSummaryRedesign.swift")
        #expect(!legacySummary.contains("CoachSaysContexts.summary(data, unit: settings.unit)"))
        #expect(!strengthSummary.contains("CoachSaysView"))
        #expect(!cardioSummary.contains("CoachSaysView"))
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

    @Test func workoutPlanDroppedItsCoachCalculatorAndLiveWorkoutUsesTheSharedCard() throws {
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
        #expect(rendering.contains("CoachSaysView(context: activeStrengthCoachSaysContext)"))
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
        let todayHeader = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(!todayHeader.contains(".cadenceStableMenu()"))
        #expect(todayHeader.contains("accessibilityIdentifier(\"home.settings\")"))
        #expect(todayHeader.contains(".cadenceFont(.bodySemibold)"))
    }
    @Test func v3CoachCardUsesImmutablePreviewWeatherStatesAndExactRoute() throws {
        let card = try source("Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift")
        let presentation = try source("CadenceCore/Sources/CadencePhoneFeatures/HomeCoachPresentation.swift")
        let preview = try source("CadenceCore/Sources/CadencePhoneFeatures/HomeCoachPreview.swift")
        let wiring = try source("Cadence/Cadence/Features/Home/HomeView+CoachPresentation.swift")
        let dashboard = try source("Cadence/Cadence/Features/Home/HomeView+Dashboard.swift")
        #expect(!presentation.contains("suggestionMessage"))
        #expect(!presentation.contains("Try \\(duration)"))
        #expect(presentation.contains("HomeCoachPreview.make("))
        #expect(card.contains("presentation.preview"))
        #expect(card.contains("Label {"))
        #expect(card.contains("home.coachSays.action"))
        #expect(card.contains("home.coachSays.why"))
        #expect(card.contains("home.coachSays.conditions"))
        #expect(card.contains("Weather off · Enable"))
        #expect(card.contains("Weather access off · Settings"))
        #expect(card.contains("Weather unavailable · Retry"))
        #expect(card.contains("Checking conditions"))
        #expect(card.contains("onEnableWeather"))
        #expect(card.contains("onRetryWeather"))
        #expect(preview.contains("HomeCoachPreviewStrength"))
        #expect(preview.contains("HomeCoachPreviewCardio"))
        #expect(preview.contains("HomeCoachPreviewBoxing"))
        #expect(preview.contains("HomeCoachPreviewYoga"))
        #expect(preview.contains("case goalAchieved"))
        #expect(wiring.contains("selectedPlanID: homeCoachSelectedPlanID"))
        #expect(!wiring.contains("selectedPlanID: nil"))
        #expect(wiring.contains("startHomeRecommendation(recommendation)"))
        #expect(!wiring.contains("homeCoachReviewRecommendation"))
        #expect(!dashboard.contains("homeCoachReviewRecommendation"))
        #expect(dashboard.contains("HomeRecommendationDetailSheet("))
    }

    @Test func v3PreviewCoversBoxingYogaAndStrengthPrescriptions() {
        let now = IphoneV3Fixtures.now
        let history = IphoneV3Fixtures.weeklyHistory
        let boxing = HomeRecommendation(
            id: "boxing",
            choice: .cardio(type: .boxing, indoor: true),
            title: "Boxing",
            reason: "Boxing works your cardio goal.",
            symbol: "figure.boxing",
            durationMinutes: 25,
            isOutdoor: false,
            timeOfDay: .morning,
            createdAt: now,
            mode: .intervals,
            intensity: .moderate,
            intervalRounds: 6,
            intervalWorkSeconds: 120,
            intervalRestSeconds: 60)
        let boxingPreview = HomeCoachPreview.make(
            recommendation: boxing, route: .recommendation(boxing),
            actionTitle: "Review boxing", history: history, cardioTargetMinutes: 150)
        #expect(boxingPreview.summary == "6 rounds × 120s work · 60s rest")
        if case .boxing(let detail) = boxingPreview.detail {
            #expect(detail.rounds == 6)
            #expect(detail.workSeconds == 120)
            #expect(detail.restSeconds == 60)
        } else {
            Issue.record("Expected boxing detail")
        }

        let yoga = HomeRecommendation(
            id: "yoga",
            choice: .yoga(flowName: "Evening flow", minutes: 24, poseCount: 8),
            title: "Evening flow",
            reason: "Yoga is 24 minutes short of your weekly goal.",
            symbol: "figure.yoga",
            durationMinutes: 24,
            isOutdoor: false,
            timeOfDay: .evening,
            createdAt: now)
        let yogaPreview = HomeCoachPreview.make(
            recommendation: yoga, route: .recommendation(yoga),
            actionTitle: "Review yoga", history: history, cardioTargetMinutes: 150)
        #expect(yogaPreview.summary == "24 min · 8 poses")
        if case .yoga(let detail) = yogaPreview.detail {
            #expect(detail.flowName == "Evening flow")
            #expect(detail.minutes == 24)
            #expect(detail.poseCount == 8)
        } else {
            Issue.record("Expected yoga detail")
        }

        let routine = HomeStrengthRoutine.fallback(preferredSets: 3, goal: .hypertrophy)
        let strength = HomeRecommendation(
            id: "strength",
            choice: .strength(routine: routine),
            title: routine.title,
            reason: "Chest has sets left this week.",
            symbol: "dumbbell.fill",
            durationMinutes: 40,
            sets: routine.plannedSetTotal,
            isOutdoor: false,
            timeOfDay: .morning,
            createdAt: now,
            targetMuscleGroups: [.chest])
        let strengthPreview = HomeCoachPreview.make(
            recommendation: strength, route: .recommendation(strength),
            actionTitle: "Review workout", history: history, cardioTargetMinutes: 150)
        #expect(strengthPreview.summary == "\(routine.exerciseCount) lifts · \(routine.plannedSetTotal) sets · About 40 min")
        if case .strength(let detail) = strengthPreview.detail {
            #expect(detail.keyExercises == routine.exerciseNames)
            #expect(detail.keyExerciseLine.contains("+"))
            #expect(detail.planID == routine.plan.id)
        } else {
            Issue.record("Expected strength detail")
        }
    }
}
