import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures

/// TDD regression locks for the 2026-12-22 Today/Find/summary/audio/scroll
/// follow-up. Rendered layout and hardware audio-session behavior are verified
/// by the PR device checklist; these keep the production wiring and pure
/// presentation contracts in place.
struct TodayWhyAudioPerformanceFollowUpTests {
    private func root() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func source(_ relativePath: String) throws -> String {
        try String(contentsOf: root().appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    // MARK: Today: inline small Why?, Yoga start tile, overflow + header order

    @Test func whyIsInlineSmallTextBesideRationaleNotATrailingColumn() throws {
        let card = try source("Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift")
        #expect(card.contains("Text(rationaleText(rationale, showsWhy: hero.showsWhy))"))
        #expect(card.contains("AttributedString(\" Why?\")"))
        #expect(card.contains("why.font = CadenceType.captionSemibold"))
        #expect(card.contains("why.link = url"))
        #expect(card.contains("cladiron://why"))
        #expect(card.contains("OpenURLAction"))
        #expect(card.contains("accessibilityAction(named: Text(\"Why?\"))"))
        #expect(!card.contains("HStack(alignment: .firstTextBaseline, spacing: 6)"))
    }

    @Test func yogaSitsNextToCardioOnTheStartRow() throws {
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")
        #expect(controls.contains("case strength, cardio, yoga"))
        #expect(controls.contains("case .yoga: return \"Yoga\""))
        #expect(controls.contains("case .yoga: return \"figure.yoga\""))
        #expect(controls.contains("case .yoga: onYoga()"))
        #expect(controls.contains("case .yoga: return \"home.start.yoga\""))
        #expect(controls.contains("if usableWidth < 280 { return 2 }"))
        #expect(controls.contains("return 3"))

        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(scroll.contains("onYoga: { yogaHomePresented = true }"))
    }

    @Test func browseRoutinesMovedFromTodayBodyIntoOverflowMenu() throws {
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("route != .browseRoutines"),
                "Browse routines is no longer an alternate body action")
        let presenter = try source("CadenceCore/Sources/CadencePhoneFeatures/RedesignPhase3Presenters.swift")
        #expect(presenter.contains("&& presentation.mainRoute != .browseRoutines"),
                "Browse routines is no longer the Today hero action")

        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        let menuStart = try #require(header.range(of: "Menu {"))
        let menuEnd = try #require(header.range(of: ".cadenceStableMenu()",
                                                range: menuStart.lowerBound..<header.endIndex))
        let menu = String(header[menuStart.lowerBound..<menuEnd.lowerBound])
        #expect(menu.contains("Label(\"Browse routines\""))
        #expect(!header.contains("Label(\"Strength routines\""))
    }

    @Test func todayTitleSitsUnderTheToolbarRow() throws {
        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        let more = try #require(header.range(of: ".accessibilityIdentifier(\"home.more\")"))
        let title = try #require(header.range(of: "Text(\"Today\")"))
        #expect(title.lowerBound > more.lowerBound,
                "Today is rendered below the toolbar row, not on it")
        #expect(header.contains("VStack(alignment: .leading, spacing: 10)"))
    }

    @Test func heroBrowseRoutinesActionIsSuppressed() {
        let now = Date(timeIntervalSince1970: 1_795_000_000)
        let history = HomeWeeklyCoachHistory(
            thisWeek: .init(strengthSessions: 0, cardioSessions: 0, yogaSessions: 0,
                            trainingDays: 0),
            lastWeek: .init(),
            weekKey: "2026-12-21")
        let input = HomeCoachPresentationInput(
            now: now, calendar: .current, isHydrating: false,
            activeSession: nil, scheduledItems: [], indoorAlternative: nil,
            justSavedWorkoutID: nil, hasEligibleCompletedHistory: false,
            hasEligiblePlan: false, weeklyHistory: history,
            recommendation: nil, weather: nil, weatherCachedAt: nil,
            weatherPreferenceEnabled: false, weatherAuthorized: false,
            unit: .kilograms, historyRevision: "why-audio-test",
            sessionStateKey: "none", selectedPlanID: nil, excludedKeys: [])
        let presentation = HomeCoachPresentation.make(input: input)
        #expect(presentation.intent == .firstUse)
        #expect(presentation.mainRoute == .browseRoutines)
        let hero = RedesignTodayHeroPresenter.make(presentation: presentation,
                                                   coachSaysEnabled: true)
        #expect(!hero.showsAction)
    }

    // MARK: Workout summary + Find counts

    @Test func workoutSummaryOmitsCoachSays() throws {
        let strength = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Redesign.swift")
        let cardio = try source("Cadence/Cadence/Features/Workout/CardioSummaryRedesign.swift")
        let legacy = try source("Cadence/Cadence/Features/Workout/WorkoutSummaryView.swift")
        for text in [strength, cardio, legacy] {
            #expect(!text.contains("CoachSaysView"))
            #expect(!text.contains("CoachSaysContexts.summary"))
        }
    }

    @Test func findShowsStrengthAndYogaRoutineCounts() {
        let rows = RedesignFindPresenter.rows(
            exerciseCount: 900, poseCount: 300,
            strengthRoutineCount: 24, yogaRoutineCount: 15)
        #expect(rows.first { $0.id == "strengthRoutines" }?.value == "24")
        #expect(rows.first { $0.id == "yogaRoutines" }?.value == "15")
        #expect(rows.first { $0.id == "exercises" }?.value == "900")
        #expect(rows.first { $0.id == "poses" }?.value == "300")
    }

    @Test func findLoadsRoutineCountsOffTheScrollingBody() throws {
        let root = try source("Cadence/Cadence/Features/Train/ExercisePickerView+FindRoot.swift")
        #expect(root.contains("strengthRoutineCount: builtInStrengthRoutineCount"))
        #expect(root.contains("yogaRoutineCount: activeYogaCatalog.map"))
        #expect(root.contains("func loadFindRoutineCountIfNeeded() async"))
        #expect(root.contains("Task.detached(priority: .utility)"))
        #expect(root.contains("WorkoutRoutineCatalog.all"))
        let picker = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(picker.contains("await loadFindRoutineCountIfNeeded()"))
    }

    // MARK: Audio session ownership — never leave music ducked/soft

    @Test func phoneCueSessionIsMixOnlyAndReleasesWhenIdle() throws {
        let session = try source("Cadence/Cadence/Shared/WorkoutAudioSession.swift")
        #expect(session.contains("options: [.mixWithOthers]"))
        #expect(!session.contains("[.duckOthers]"))
        #expect(!session.contains(".duckOthers,"))
        #expect(session.contains("static func acquireHold()"))
        #expect(session.contains("static func releaseHold("))
        #expect(session.contains("static func playCue(duration:"))
        #expect(session.contains("static func beginSpeech()"))
        #expect(session.contains("static func endSpeechCue(keepActive:"))
        #expect(session.contains("setActive(false, options: .notifyOthersOnDeactivation)"))
        #expect(session.contains("retireIfIdle()"))

        let app = try source("Cadence/Cadence/CadenceApp.swift")
        #expect(app.contains("options: [.mixWithOthers]"))
        #expect(!app.contains("setActive(true"))
        #expect(!app.contains("[.duckOthers]"))
    }

    @Test func speechClearsDuckingAfterEveryUtterance() throws {
        let interval = try source("Cadence/Cadence/Shared/IntervalCues.swift")
        #expect(interval.contains("final class IntervalCues: NSObject, AVSpeechSynthesizerDelegate"))
        #expect(interval.contains("beginSpeech()"))
        #expect(interval.contains("endSpeechCue(keepActive: true)"))
        #expect(interval.contains("synth.delegate = self"))
        #expect(interval.contains("WorkoutAudioSession.deactivateSession()"))
        #expect(interval.contains("WorkoutAudioSession.playCue(duration: player.duration)"))

        let yoga = try source("Cadence/Cadence/Features/Yoga/YogaVoiceCoach.swift")
        #expect(yoga.contains("final class YogaVoiceCoach: NSObject, AVSpeechSynthesizerDelegate"))
        #expect(yoga.contains("WorkoutAudioSession.acquireHold()"))
        #expect(yoga.contains("WorkoutAudioSession.beginSpeech()"))
        #expect(yoga.contains("WorkoutAudioSession.endSpeechCue(keepActive: false)"))
        #expect(yoga.contains("synth.delegate = self"))
        #expect(yoga.contains("didFinish utterance"))
        #expect(yoga.contains("didCancel utterance"))

        let tone = try source("Cadence/Cadence/Shared/TonePlayer.swift")
        #expect(tone.contains("WorkoutAudioSession.playCue(duration:"))
        #expect(!tone.contains("configureForCues"))
        let cues = try source("Cadence/Cadence/Shared/WorkoutCues.swift")
        #expect(cues.contains("WorkoutAudioSession.playCue(duration:"))
        #expect(!cues.contains("configureForCues"))

        let watchSession = try watch("WatchWorkoutAudioSession.swift")
        #expect(watchSession.contains("options: [.mixWithOthers]"))
        #expect(!watchSession.contains("[.duckOthers]"))
        #expect(watchSession.contains("deactivateNotifyingOthers()"))
    }

    // MARK: Main-actor / scroll audit: heavy reads stay off-main

    @Test func progressHistoryLoadsAndAggregatesOffMain() throws {
        let mirror = try source("Cadence/Cadence/Features/Progress/ProgressHistoryMirror.swift")
        #expect(mirror.contains("struct ProgressHistorySnapshot: Equatable, Sendable"))
        #expect(mirror.contains("Task.detached(priority: .utility)"))
        #expect(mirror.contains("let background = ModelContext(container)"))
        #expect(mirror.contains("progressHistoryGeneration == generation"))
        #expect(!mirror.contains("sessions = loadedSessions"))
        #expect(!mirror.contains("modelContext.fetch(FetchDescriptor<WorkoutSession>"))
        #expect(mirror.contains("descriptor.fetchLimit = 1"))

        let view = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(view.contains("@State var progressHistory = ProgressHistorySnapshot.empty"))
        #expect(!view.contains("@State var sessions: [WorkoutSession]"))
        #expect(!view.contains("var activeSessions: [WorkoutSession]"))
        #expect(!view.contains("@Query"))

        let preparation = try source("Cadence/Cadence/Features/Progress/ProgressView+Preparation.swift")
        #expect(!preparation.contains("let sessions = activeSessions"))
        #expect(!preparation.contains("activeSessions"))
        #expect(preparation.contains("consistencyDates = progressHistory.consistencyDates"))
        let heatmap = try source("Cadence/Cadence/Features/Progress/ConsistencyHeatmapView.swift")
        #expect(heatmap.contains("let sessionDates: [Date]"))
        #expect(!heatmap.contains("let sessions: [WorkoutSession]"))
    }

    @Test func watchScrollListsDecodeSavedRoutinesOffMain() throws {
        let routines = try watch("WatchRoutinesLibraryView.swift")
        #expect(routines.contains("@State private var customStrength: [WatchStrengthRoutine] = []"))
        #expect(routines.contains("Task.detached(priority: .utility)"))
        #expect(routines.contains("ModelContext(container)"))
        #expect(routines.contains("routine.decodedPlan()"))
        #expect(!routines.contains("return customRoutines.compactMap"))
        #expect(!routines.contains("CustomYogaRoutineStore.all(in: context)"))

        let yoga = try watch("WatchYogaHomeView.swift")
        let detached = try #require(yoga.range(of: "Task.detached(priority: .userInitiated)"))
        let customFetch = try #require(yoga.range(of: "FetchDescriptor<CustomYogaRoutine>"))
        let featuredSort = try #require(yoga.range(of: "englishName <"))
        #expect(detached.lowerBound < customFetch.lowerBound)
        #expect(customFetch.lowerBound < featuredSort.lowerBound)
        #expect(!yoga.contains("CustomYogaRoutineStore.all(in: context)"))
        #expect(!yoga.contains("CustomYogaRoutineStore.plan(for:"))
    }

    @Test func imagePipelinesShareDecodeAndDoNotCancelForScrolledRows() throws {
        let exercise = try source("Cadence/Cadence/Shared/ExerciseImagePipeline.swift")
        let yoga = try source("Cadence/Cadence/Shared/YogaImagePipeline.swift")
        for pipeline in [exercise, yoga] {
            #expect(!pipeline.contains("withTaskCancellationHandler"))
            #expect(pipeline.contains("inFlight"))
            #expect(pipeline.contains("Task.detached(priority: .userInitiated)"))
            #expect(pipeline.contains("NSCache<NSString, CachedImage>"))
        }
    }
}
