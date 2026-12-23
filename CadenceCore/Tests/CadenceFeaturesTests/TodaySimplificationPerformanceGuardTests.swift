import Foundation
import Testing

/// Structural guards for the 2026-12-22 phone field follow-up: simplified
/// Today, heart-only Supporter badge, History on Progress, Calendar's native
/// large title/toolbar, off-main Home/active-workout/Find work, bounded image
/// decodes, visible partner turn status, and Watch stop on phone inactivity.
struct TodaySimplificationPerformanceGuardTests {
    private func source(_ relativePath: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relativePath), encoding: .utf8)
    }

    // MARK: Simplified Today

    @Test func todayShowsOnlyCoachWeatherAndStrengthCardio() throws {
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        let controls = try source("Cadence/Cadence/Features/Home/HomeWorkoutStartControls.swift")

        #expect(scroll.contains("dashboardTopContent(presentation: presentation,"))
        #expect(scroll.contains("workoutStartControls"))
        #expect(!scroll.contains("YogaHomeEntryCard()"))
        #expect(!scroll.contains("HomeObservationsBar("))
        #expect(!scroll.contains("TodayWeekRingsCard"))
        #expect(!scroll.contains("TodayIndoorAlternativeCard"))
        #expect(!scroll.contains("homeRemainingScheduleSection"))
        #expect(!scroll.contains("homeHistorySection"))

        let topStart = try #require(content.range(of: "func dashboardTopContent"))
        let coachStart = try #require(content.range(of: "func coachSaysPanel",
                                                   range: topStart.lowerBound..<content.endIndex))
        let topBody = String(content[topStart.lowerBound..<coachStart.lowerBound])
        #expect(topBody.contains("coachSaysPanel("))
        #expect(!topBody.contains("HomeRecommendedForYouCard"))
        #expect(!topBody.contains("HomeTodayScheduleCard"))
        #expect(!topBody.contains("TodayWeekRingsCard"))
        #expect(!topBody.contains("HomeObservationsBar"))

        #expect(controls.contains("private enum LaunchTile"))
        #expect(controls.contains("case strength, cardio, yoga"))
        #expect(!controls.contains("case .run"))
        #expect(!controls.contains("case .walk"))
        #expect(controls.contains("case .yoga: return \"Yoga\""))
        #expect(controls.contains("case .yoga: onYoga()"))
        #expect(!controls.contains("HomeStartList.rows(recentCardio:"))
        #expect(controls.contains("All activities"))
        #expect(controls.contains("showingAllActivities = true"))
        #expect(controls.contains("CardioTypePickerView("))
        #expect(controls.contains("case .strength: onQuickLift()"))
        #expect(controls.contains("case .cardio: onQuickCardio()"))
    }

    @Test func removedTodayItemsRemainReachableFromHeaderOverflow() throws {
        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(header.contains("Menu {"))
        #expect(header.contains("accessibilityIdentifier(\"home.more\")"))
        #expect(header.contains(".cadenceStableMenu()"))
        #expect(!header.contains("History"))
        for label in ["Browse routines", "Yoga", "Saved workouts", "This Week",
                      "Fill the Gaps", "Easy options"] {
            #expect(header.contains("Label(\"\(label)\""), "overflow missing \(label)")
        }
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(scroll.contains("onRoutines: startStrengthRoutines"))
        #expect(scroll.contains("onYoga: { yogaHomePresented = true }"))
        #expect(scroll.contains("onSavedWorkouts: { path.append(HomeRoute.savedWorkouts) }"))
        #expect(scroll.contains("onThisWeek: { rootTabSelection.wrappedValue = .progress }"))
        #expect(scroll.contains("onFillGaps: { fillGapsPresented = true }"))
        #expect(scroll.contains("onEasyOptions: { recoveryOptionsPresented = true }"))
    }

    @Test func supporterBadgeIsHeartOnlyAndTapsShowThanks() throws {
        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(header.contains("Image(systemName: badge.systemImage)"))
        #expect(!header.contains("Text(badge.text)"))
        #expect(header.contains(".accessibilityHint(\"Shows a thank-you message\")"))
        #expect(header.contains("Haptics.selection()"))
        #expect(header.contains("onSupporterTap()"))

        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        #expect(scroll.contains("UIAccessibility.post("))
        #expect(scroll.contains("argument: String(localized: \"Thank you for supporting us\"))"))
        #expect(scroll.contains(".alert(\"Thank you for supporting us\", isPresented: $supporterThanksPresented)"))
        #expect(scroll.contains("supporterThanksPresented = true"))
    }

    @Test func weatherRowShowsAbbreviatedDateInsteadOfOldHeaderOrAttribution() throws {
        let card = try source("Cadence/Cadence/Features/Home/HomeCoachSaysCard.swift")
        #expect(card.contains("var dateText: String"))
        #expect(card.contains("Text(verbatim: dateText)"))
        #expect(!card.contains("Text(\"Apple Weather\")"))
        let date = try source("Cadence/Cadence/Features/Home/HomeView+WeatherDate.swift")
        #expect(date.contains("f.setLocalizedDateFormatFromTemplate(\"EEEMMMd\")"))
        #expect(date.contains("var weatherDateText: String"))
        let home = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        #expect(!home.contains("headerDateText"))
        #expect(!home.contains("headerDateFormatter"))
        let content = try source("Cadence/Cadence/Features/Home/HomeView+DashboardContent.swift")
        #expect(content.contains("dateText: weatherDateText"))
    }

    @Test func workoutHistoryLivesOnProgressNotToday() throws {
        let progress = try source("Cadence/Cadence/Features/Progress/ProgressView.swift")
        #expect(progress.contains("weeklyVolume, muscles, tests, history"))
        #expect(progress.contains("path.append(ProgressDetailRoute.history)"))
        #expect(progress.contains("accessibilityIdentifier: \"progress.history\""))
        let phase5 = try source("Cadence/Cadence/Features/Progress/ProgressView+Phase5.swift")
        #expect(phase5.contains("case .history:\n            HistoryView(path: $path)"))
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let header = try source("Cadence/Cadence/Features/Home/TodayRedesignViews.swift")
        #expect(!scroll.contains("home.history"))
        #expect(!header.contains("home.history"))
    }

    @Test func calendarUsesNativeLargeTitleAndToolbar() throws {
        let calendar = try source("Cadence/Cadence/Features/Calendar/CalendarView.swift")
        #expect(calendar.contains(".navigationTitle(\"Calendar\")"))
        #expect(calendar.contains(".navigationBarTitleDisplayMode(.large)"))
        #expect(!calendar.contains(".toolbar(.hidden, for: .navigationBar)"))
        #expect(!calendar.contains("calendarTopHeader"))
        #expect(calendar.contains("ToolbarItemGroup(placement: .topBarTrailing)"))
        #expect(calendar.contains("calendar.addWorkout"))
        #expect(calendar.contains("accessibilityIdentifier: \"calendar.settings\""))
    }

    // MARK: Performance

    @Test func homeHistorySummaryLoadsOffMainAndFeedsCacheKeys() throws {
        let mirror = try source("Cadence/Cadence/Features/Home/HomeHistoryMirror.swift")
        #expect(mirror.contains("struct HomeHistorySnapshot: Equatable, Sendable"))
        #expect(mirror.contains("let resumableDescriptor = FetchDescriptor<WorkoutSession>"))
        #expect(mirror.contains("Task.detached(priority: .utility)"))
        #expect(mirror.contains("let bg = ModelContext(container)"))
        #expect(mirror.contains("snapshot.hasEligibleCompletedHistory ="))
        #expect(!mirror.contains("sessions = loadedSessions"))
        #expect(!mirror.contains("cardio = (try? context.fetch"))
        #expect(!mirror.contains("mindfulnessSessions = (try? context.fetch"))

        let home = try source("Cadence/Cadence/Features/Home/HomeView.swift")
        let signatureStart = try #require(home.range(of: "var coachSignature: HomeCoachModel.Signature"))
        let signatureBody = String(home[signatureStart.lowerBound...].prefix(1_100))
        #expect(signatureBody.contains("sessionCount: homeHistorySnapshot.sessionCount"))
        #expect(signatureBody.contains("cardioCount: homeHistorySnapshot.cardioCount"))
        #expect(!signatureBody.contains("sessions:"))
        #expect(!signatureBody.contains("cardio:"))

        let cache = try source("Cadence/Cadence/Features/Home/HomeActivityCache.swift")
        #expect(cache.contains("sessionsStamp: homeHistorySnapshot.sessionsStamp"))
        #expect(cache.contains("cardioStamp: homeHistorySnapshot.cardioStamp"))
        #expect(!cache.contains("HomeHistoryStamp.make"))

        let identity = try source("Cadence/Cadence/Features/Home/HomeTaskIdentities.swift")
        #expect(identity.contains("let sessionsStamp: String"))
        #expect(identity.contains("let cardioStamp: String"))
        let lifecycle = try source("Cadence/Cadence/Features/Home/HomeView+DashboardLifecycle.swift")
        #expect(lifecycle.contains("sessionsStamp: homeHistorySnapshot.sessionsStamp"))
        #expect(lifecycle.contains("cardioStamp: homeHistorySnapshot.cardioStamp"))

        let projection = try source("Cadence/Cadence/Features/Home/HomeView+TodayProjectionCache.swift")
        #expect(projection.contains("sessionCount: homeHistorySnapshot.sessionCount"))
        #expect(projection.contains("mindfulnessCount: homeHistorySnapshot.mindfulnessCount"))
        let recommendation = try source("Cadence/Cadence/Features/Home/HomeView+Recommendation.swift")
        #expect(recommendation.contains("sessionCount: homeHistorySnapshot.sessionCount"))
        #expect(recommendation.contains("\"\\(homeHistorySnapshot.sessionCount)\""))
    }

    @Test func workoutAndFindRequestsBuildOffMainWithBoundedReads() throws {
        let suggestedWorkout = try source("Cadence/Cadence/Features/Home/HomeView+SuggestedWorkout.swift")
        #expect(suggestedWorkout.contains("Task.detached(priority: .userInitiated)"))
        #expect(suggestedWorkout.contains("let bg = ModelContext(container)"))
        #expect(suggestedWorkout.contains("WorkoutRepository.allExercises(bg)"))
        #expect(!suggestedWorkout.contains("WorkoutRepository.allExercises(context)"))
        #expect(suggestedWorkout.contains("presentSuggestedWorkout(request)"))

        let suggestedCardio = try source("Cadence/Cadence/Features/Home/HomeView+SuggestedCardio.swift")
        #expect(suggestedCardio.contains("nonisolated static func cardioSnapshots(from container: ModelContainer?)"))
        #expect(suggestedCardio.contains("let snapshots = await Task.detached(priority: .userInitiated)"))
        let todayCardio = try source("Cadence/Cadence/Features/Home/HomeView+TodayCardio.swift")
        #expect(todayCardio.contains("Self.cardioSnapshots(from: container)"))
        #expect(!todayCardio.contains("func cardioSnapshots() -> [CardioSuggestionSnapshot]"))

        let request = try source("Cadence/Cadence/Features/Home/SuggestedExerciseRequest.swift")
        #expect(request.contains("struct SuggestedExerciseRequest: Identifiable, Sendable"))
        #expect(request.contains("static func makeAsync(container: ModelContainer"))
        #expect(request.contains("let background = ModelContext(container)"))
        #expect(request.contains("Task.detached(priority: .userInitiated)"))
        #expect(request.contains("schedule: CoachSchedulePreferences"))

        let suggest = try source("Cadence/Cadence/Features/Train/SessionView+SuggestExercise.swift")
        #expect(suggest.contains("func makeSuggestedExerciseRequestAsync() async"))
        #expect(suggest.contains("SuggestedExerciseRequestFactory.makeAsync("))
        #expect(suggest.contains("ExerciseCatalogSnapshot.exercise(named: name, in: context)"))
        #expect(!suggest.contains("WorkoutRepository.allExercises"))

        let addSheet = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift")
        #expect(!addSheet.contains("@Query(sort: \\Exercise.name)"))
        #expect(addSheet.contains("ExerciseCatalogSnapshot.load(from: container)"))
        #expect(addSheet.contains("ExerciseCatalogSnapshot.exercise(id: entry.id, in: context)"))
        let rows = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet+Rows.swift")
        #expect(rows.contains("func addRow(_ entry: ExerciseCatalogEntry)"))
        #expect(rows.contains("entry.id.uuidString"))

        let refresh = try source("Cadence/Cadence/Features/Train/SessionView+Refresh.swift")
        #expect(refresh.contains("WorkoutRepository.exercises(\n                named: bgSession.plannedExerciseNames, in: bg)"))
        #expect(!refresh.contains("FetchDescriptor<Exercise>"))
        let state = try source("Cadence/Cadence/Features/Train/SessionView+State.swift")
        #expect(state.contains("WorkoutRepository.exercises(named: names, in: context)"))
        #expect(!state.contains("allExercises(context)"))

        let pickerSearch = try source("Cadence/Cadence/Features/Train/ExercisePickerSearch.swift")
        #expect(pickerSearch.contains("Task.detached(priority: .userInitiated)"))
        #expect(pickerSearch.contains("ExerciseCatalogSnapshot.load(from: container)"))
        let pickerView = try source("Cadence/Cadence/Features/Train/ExercisePickerView.swift")
        #expect(pickerView.contains("let computed = await Task.detached(priority: .userInitiated) { currentSearch.outcome(for: requested) }.value"))
        #expect(!pickerView.contains("outcome = search.outcome(for: query)"))

        let repository = try source("CadenceCore/Sources/CadenceCore/WorkoutRepository.swift")
        #expect(repository.contains("public static func exercises(named names: [String], in context: ModelContext)"))
        #expect(repository.contains("public static func frequentlyUsedExerciseIDs("))
        #expect(repository.contains("predicate: #Predicate { requested.contains($0.name) }"))
        let snapshot = try source("CadenceCore/Sources/CadenceWorkoutFeatures/ExerciseCatalogSnapshot.swift")
        #expect(snapshot.contains("public static func exercise(named name: String, in context: ModelContext)"))
        #expect(snapshot.contains("frequentlyUsedExerciseIDs(context, limit: 12)"))
    }

    @Test func imageDecodeIsBoundedConcurrentAndSharedDecodesSurviveCallerCancel() throws {
        let pipeline = try source("Cadence/Cadence/Shared/ExerciseImagePipeline.swift")
        #expect(pipeline.contains("private actor ExerciseImageDecodeLimiter"))
        #expect(pipeline.contains("ExerciseImageDecodeLimiter(limit: 3)"))
        #expect(pipeline.contains("await Self.limiter.acquire()"))
        #expect(pipeline.contains("await Self.limiter.release()"))
        #expect(!pipeline.contains("withTaskCancellationHandler"))
        #expect(!pipeline.contains("existing.cancel()"))
        #expect(pipeline.contains("Task(priority: .utility)"))
        #expect(pipeline.contains("inFlight"))
    }

    @Test func partnerFocusBannerNamesCurrentAndNextLifter() throws {
        let strip = try source("Cadence/Cadence/Features/Train/SessionView+PartnerStrip.swift")
        #expect(strip.contains("var partnerCurrentTurn:"))
        #expect(strip.contains("var partnerNextTurn:"))
        #expect(strip.contains("var partnerFocusTurnBanner: some View"))
        #expect(strip.contains("String(localized: \"Lifting now\")"))
        #expect(strip.contains("String(localized: \"Up next\")"))
        #expect(strip.contains("identifier: \"session.partner.current\""))
        #expect(strip.contains("identifier: \"session.partner.next\""))
        #expect(strip.contains(".accessibilityIdentifier(\"session.partnerFocusBanner\")"))
        #expect(strip.contains("Text(\"Lifting now\")"))

        let layout = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocusLayout.swift")
        #expect(layout.components(separatedBy: "partnerFocusTurnBanner").count - 1 >= 2)
        let phoneMain = try #require(layout.range(of: "strengthFocusMainContent(isLarge: false"))
        let beforePhoneMain = String(layout[..<phoneMain.lowerBound])
        let lastBanner = try #require(beforePhoneMain.range(of: "partnerFocusTurnBanner", options: .backwards))
        #expect(lastBanner.lowerBound > beforePhoneMain.range(of: "if hasPartners")!.lowerBound)
        let focus = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocus.swift")
        #expect(focus.contains("let nextPerformer: String? = hasPartners ? partnerNextTurn?.name ?? partnerCurrentTurn?.name : nil"))
        #expect(focus.contains("return nextPerformer.map { \"\\($0) · \\(base)\" } ?? base"))
    }

    // MARK: Watch ends with phone inactivity

    @Test func phoneInactivityFinalizerStopsThePhoneOwnedWatchWorkout() throws {
        let root = try source("Cadence/Cadence/App/RootTabView.swift")
        #expect(root.contains("model.stopWatchWorkout(forPhoneSessionID: session.id)"))
        #expect(!root.contains("model.stopWatchWorkout()\n            if let scheduledID"))

        let appModel = try source("Cadence/Cadence/App/AppModel.swift")
        #expect(appModel.contains("func stopWatchWorkout(forPhoneSessionID sessionID: UUID)"))
        #expect(appModel.contains("WatchHeartRateRouteStore().requestID(for: sessionID)"))
        #expect(appModel.contains("watchHRConnection.identity.flatMap"))
        #expect(appModel.contains("pendingWatchStopCommands"))
        #expect(appModel.contains("private func deliverWatchStop("))
        #expect(appModel.contains("session.transferUserInfo(command.payload)"))
        let activationStart = try #require(appModel.range(of: "fileprivate func watchActivationCompleted"))
        let activationBody = String(appModel[activationStart.lowerBound...].prefix(900))
        let stopFlush = try #require(activationBody.range(of: "pendingWatchStopCommands"))
        let startFlush = try #require(activationBody.range(of: "pendingWatchStartType"))
        #expect(stopFlush.lowerBound < startFlush.lowerBound)

        let sync = try source("Cadence/Cadence Watch App Watch App/WatchWorkoutManagerSync.swift")
        #expect(sync.contains("block delayed start resurrection"))
    }
}
