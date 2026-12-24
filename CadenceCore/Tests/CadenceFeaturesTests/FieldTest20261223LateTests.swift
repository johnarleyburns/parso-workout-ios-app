import CadenceCore
import Foundation
import Testing
@testable import CadenceFeatures
@testable import CadencePhoneFeatures
@testable import CadenceWorkoutFeatures

/// Field test, evening of 2026-12-23. One section per reported item.
struct FieldTest20261223LateTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    private func chunk(_ text: String, from: String, to: String) throws -> String {
        let start = try #require(text.range(of: from))
        let end = try #require(text.range(of: to, range: start.upperBound..<text.endIndex))
        return String(text[start.lowerBound..<end.lowerBound])
    }

    // MARK: Watch heart rate from the phone

    @MainActor
    @Test func repeatedStartWhileConnectingKeepsTheCurrentWatchWorkout() {
        let relay = WatchHRRelay()
        #expect(!relay.shouldKeepCurrentStart(requestedType: "run", currentType: nil))
        let id = UUID()
        relay.begin(requestID: id, launchingWatchApp: true)
        #expect(relay.isConnecting)
        #expect(relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
        relay.watchAppLaunched()
        #expect(relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
        relay.acknowledged()
        #expect(relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
        #expect(relay.receive(bpm: 120, requestID: id))
        #expect(!relay.isConnecting)
        #expect(relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
        #expect(!relay.shouldKeepCurrentStart(requestedType: "cycle", currentType: "run"))
    }

    @MainActor
    @Test func aFailedOrCancelledRequestCanBeStartedAgain() {
        let relay = WatchHRRelay()
        relay.begin()
        relay.timeout()
        #expect(!relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
        relay.begin()
        relay.fail("x")
        #expect(!relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
        relay.begin()
        relay.cancel()
        #expect(!relay.shouldKeepCurrentStart(requestedType: "run", currentType: "run"))
    }

    @Test func continueNeverStopsAWatchThatIsStillConnecting() {
        let connecting = PreWorkoutHRState(watchBPM: nil, strapConnected: false,
                                           watchRequested: true, relayBusy: true)
        #expect(!PreWorkoutHRPresenter.stopsWatchOnContinue(connecting))
        #expect(PreWorkoutHRPresenter.continueAction(connecting) == .watch)
        #expect(PreWorkoutHRPresenter.continueLabel(connecting) == "Continue with Apple Watch")
        let idle = PreWorkoutHRState(watchBPM: nil, strapConnected: false,
                                     watchRequested: true, relayBusy: false)
        #expect(PreWorkoutHRPresenter.stopsWatchOnContinue(idle))
        #expect(PreWorkoutHRPresenter.continueAction(idle) == .none)
    }

    @Test func connectScreenSaysConnectingInsteadOfConnect() {
        #expect(RedesignHRConnectPresenter.appleWatchStatus(available: true, bpm: nil, connecting: true)
                == "Connecting…")
        #expect(RedesignHRConnectPresenter.appleWatchStatus(available: true, bpm: 90, connecting: true)
                == "Live")
    }

    @Test func watchAdoptsARepeatedPhoneStartInsteadOfRejectingIt() {
        func state(active: Bool = true, awaiting: Bool = false, request: String? = nil,
                   type: String? = "run", ownCardio: Bool = false) -> WatchPhoneAdoptionPolicy.State {
            .init(isActive: active, awaitingPhoneCommand: awaiting, currentRequestID: request,
                  currentType: type, hasWatchOwnedCardio: ownCardio)
        }
        #expect(WatchPhoneAdoptionPolicy.canAdopt(state(awaiting: true, type: "other"), requestedType: "run"))
        #expect(WatchPhoneAdoptionPolicy.canAdopt(state(request: "A"), requestedType: "run"))
        #expect(!WatchPhoneAdoptionPolicy.canAdopt(state(request: "A"), requestedType: "strength"))
        #expect(!WatchPhoneAdoptionPolicy.canAdopt(state(), requestedType: "run"),
                "A workout started on the Watch is never taken over")
        #expect(!WatchPhoneAdoptionPolicy.canAdopt(state(request: "A", ownCardio: true), requestedType: "run"))
        #expect(!WatchPhoneAdoptionPolicy.canAdopt(state(active: false, awaiting: true), requestedType: "run"))
    }

    /// WatchConnectivity calls handlers on a background queue; one formed inline
    /// in a `@MainActor` method traps there and closes the Watch app.
    @Test func noWatchFileFormsAnInlineConnectivityHandler() throws {
        let relay = try watch("WatchWorkoutManager+HeartRatePolling.swift")
        #expect(relay.contains("nonisolated static func liveSendErrorHandler"))
        #expect(relay.components(separatedBy: "errorHandler: Self.liveSendErrorHandler(").count - 1 == 2)
        for name in ["WatchWorkoutManager+HeartRatePolling.swift", "WatchWorkoutManagerSync.swift",
                     "WatchWorkoutManager+HeartRateOutbox.swift", "WatchWorkoutManager.swift"] {
            let file = try watch(name)
            #expect(file.range(of: "(replyHandler|errorHandler): *\\{", options: .regularExpression) == nil, "\(name)")
        }
    }

    @Test func aStaleWatchCardioRecordIsSettledBeforeAnyNewWorkout() throws {
        let start = try chunk(watch("WatchWorkoutManager.swift"), from: "func startWorkout(type rawType",
                              to: "phoneLaunchPendingSince = nil")
        #expect(start.contains("settleOrphanCardioRecord()"))
    }

    // MARK: Watch music volume

    @Test func watchSpeechIsRenderedAndNeverSpokenByTheSystem() throws {
        let driver = try watch("WatchCueAVDrivers.swift")
        #expect(driver.contains("synthesizer.write(utterance, toBufferCallback:"))
        #expect(driver.contains("AVAudioPlayer(contentsOf: job.writer.url)"))
        for name in ["WatchCueAVDrivers.swift", "WatchCueAudioHub.swift", "WatchWorkoutVoiceCoach.swift",
                     "WatchTripleCue.swift", "WatchIntervalHaptics.swift"] {
            let file = try watch(name)
            #expect(!file.contains("synthesizer.speak("), "\(name) quiets the user's music")
            #expect(!file.contains("duckOthers"), "\(name)")
        }
    }

    // MARK: Watch screens

    @Test func aboutIsTheRightmostLauncherPage() throws {
        let root = try watch("WatchRootView.swift")
        let last = try #require(root.range(of: ".tag(", options: .backwards))
        #expect(root[..<last.lowerBound].hasSuffix("WatchAboutView(isTopLevel: true)"))
        #expect(root[last.lowerBound...].hasPrefix(".tag(5)"))
        #expect(root.contains("count: 6"))
    }

    @Test func heartRateZoneHasNoDot() throws {
        for name in ["WatchCardioMetricFaces.swift", "WatchCardioDetailFaces.swift", "WatchIntervalPhaseViews.swift"] {
            #expect(!(try watch(name)).contains("· Z\\("), "\(name)")
        }
    }

    @Test func zoneLabelsStayOnOneLine() throws {
        let row = try chunk(watch("WatchLiveHeartChart.swift"), from: "Text(zone.0)", to: "GeometryReader")
        #expect(row.contains(".lineLimit(1)"))
        #expect(row.contains(".fixedSize()"))
        #expect(!row.contains(".frame(width:"))
    }

    @Test func yogaRoutineRowsHaveAChevronAndNoPhoto() throws {
        let row = try chunk(watch("WatchYogaHomeView.swift"), from: "private func routineLink", to: "private func poseRow")
        #expect(!row.contains("Thumbnail"))
        #expect(row.contains("chevron.right"))
    }

    @Test func activePoseTitleStaysInTheClockRowLeftOfTheClock() {
        // 40, 41, 42, 44, 45, 46 and 49 mm.
        for (width, height) in [(162.0, 197.0), (176, 215), (187, 223), (184, 224), (198, 242), (208, 248), (205, 251)] {
            let title = WatchTickerPresentation.clockRowWidth(screenWidth: width)
            #expect(title < WatchTickerPresentation.toolbarWidth)
            #expect(8 + title + 54 <= width)
            // A navigation bar inflates the inset; the row must not follow it down.
            let row = WatchTickerPresentation.clockRowHeight(reportedInset: 60, screenHeight: height)
            #expect(row < 40)
            #expect(WatchTickerPresentation.clockRowHeight(reportedInset: 28, screenHeight: height) == 28)
        }
    }

    @Test func poseListIsPreparedOnceAndIgnoresTheRoutineClock() throws {
        let player = try watch("WatchYogaRoutinePlayerView.swift")
        #expect(player.contains(".equatable()"))
        #expect(player.contains("WatchYogaPoseListRow.rows(plan: plan"))
        #expect(player.contains(".environment(\\.watchTickerPaused, showingPoseList)"))
        let list = try watch("WatchYogaPoseListView.swift")
        #expect(list.contains("List {"))
        #expect(!list.contains("text(for:"))
        for name in ["WatchYogaHomeView.swift", "WatchYogaRoutineDetailView.swift"] {
            #expect((try watch(name)).contains("LazyVStack"), "\(name)")
        }
        let thumbnail = try watch("WatchYogaScaledThumbnail.swift")
        #expect(!thumbnail.contains("WatchYogaImageCache.image(for:"), "No full-size decoding while scrolling")
        #expect(WatchYogaPoseListRow(index: 2, name: "Tree").number == "3")
    }

    @Test func yogaControlsUseTheStrengthIcons() throws {
        let yoga = try watch("WatchYogaPauseSummaryView.swift")
        for icon in ["pause.fill", "play.fill", "WatchPhasePresentation.endSystemImage", "forward.end.fill", "list.bullet"] {
            #expect(yoga.contains(icon), "\(icon)")
        }
    }

    @Test func editLastSetIsGoneFromTheWatch() throws {
        #expect(!(try watch("WatchRestView.swift")).contains("editSet"))
        #expect(!(try watch("WatchScreenshotCatalog.swift")).contains("TodaySets"))
        #expect((try? watch("WatchTodaySetsViews.swift")) == nil)
        #expect((try? watch("WatchSetsFilterView.swift")) == nil)
    }

    // MARK: Phone Home

    @Test func recommendedCardIsOneCompactButton() throws {
        let file = try source("Cadence/Cadence/Features/Home/HomeRecommendedForYouCard.swift")
        let card = try chunk(file, from: "struct HomeRecommendedForYouCard: View", to: "private var timeText")
        #expect(card.components(separatedBy: "Button {").count - 1 == 1)
        #expect(!card.contains("recommendation.reason"))
        #expect(!card.contains("sparkles"))
        #expect(!card.contains("info.circle"))
        #expect(!card.contains("play.fill"))
        let title = try #require(card.range(of: "Text(recommendation.title)"))
        let icon = try #require(card.range(of: "Image(systemName: recommendation.symbol)"))
        let chevron = try #require(card.range(of: "chevron.right"))
        #expect(title.lowerBound < icon.lowerBound)
        #expect(icon.lowerBound < chevron.lowerBound)
        #expect(card.contains(".sheet(isPresented: $showDetails)"))
    }

    @Test func dateAndWeatherSitAboveTheRecommendation() throws {
        let scroll = try source("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let column = try chunk(scroll, from: "private var todayPrimaryColumn", to: "private var weeklyDashboardScroll")
        let conditions = try #require(column.range(of: "homeConditionsRow"))
        let recommendation = try #require(column.range(of: "homeTodayScheduleOrRecommendationContent"))
        #expect(conditions.lowerBound < recommendation.lowerBound)
    }

    @Test func conditionsRowAlwaysHasSomethingToShow() {
        let display = HomeCoachWeatherDisplay(conditionText: "Clear", temperatureText: "72°F",
                                              symbolName: "sun.max.fill", isUnsafe: false, hazardReason: nil)
        #expect(HomeConditionsPresenter.content(display: display, status: .available) == .weather(display))
        #expect(HomeConditionsPresenter.content(display: nil, status: .disabled) == .enable)
        #expect(HomeConditionsPresenter.content(display: nil, status: .denied) == .openSettings)
        #expect(HomeConditionsPresenter.content(display: nil, status: .checking) == .checking)
        #expect(HomeConditionsPresenter.content(display: nil, status: .unavailable) == .retry)
        #expect(HomeConditionsPresenter.content(display: nil, status: .available) == .retry)
        #expect(HomeConditionsPresenter.weatherText(display) == "72°F · Clear")
    }

    @Test func startTilesAreHalfTheirFormerHeight() {
        // 132 pt content plus 16 pt padding above and below.
        #expect(LayoutMetrics.startTileHeight == (132 + 32) / 2)
    }

    // MARK: Phone strength

    @Test func restScreenHasNoEffortEntryAndNoAddThirty() throws {
        let rest = try source("Cadence/Cadence/Features/Train/StrengthRestSurface.swift")
        #expect(!rest.contains("+30"))
        #expect(!rest.contains("ffortCard"))
        let card = try source("Cadence/Cadence/Features/Train/StrengthSetFlowViews.swift")
        let reps = try #require(card.range(of: "identifierPrefix: \"strength.set.reps\""))
        let effort = try #require(card.range(of: "StrengthEffortCard("))
        #expect(reps.lowerBound < effort.lowerBound)
        let log = try source("Cadence/Cadence/Features/Train/SessionView+StrengthFocus.swift")
        #expect(log.contains("rpe: settings.showStrengthEffort ? draft.effort : nil"))
    }

    @Test func effortIsOptionalOnTheSetBeingEntered() {
        var draft = StrengthFocusDraft(
            exerciseID: UUID(), editingSetID: nil, weight: 60, reps: 8, hasExplicitWeight: true,
            bodyweight: false, nonWeighted: false, performerID: nil, setNumber: 1, setTotal: 3,
            isBarbell: false, barWeightKg: nil, effort: nil, effortMode: .rir, unit: .kilograms)
        draft.toggleEffort(.two)
        #expect(draft.effort == 8)
        draft.toggleEffort(.zero)
        #expect(draft.effort == 10)
        draft.toggleEffort(.zero)
        #expect(draft.effort == nil)
    }

    @Test func suggestAnotherReplacesDetailsAndAcceptingOpensSetEntry() throws {
        let detail = try source("Cadence/Cadence/Features/Train/ExerciseDetailView.swift")
        let menu = try chunk(detail, from: "Menu {", to: "detail.favorite")
        #expect(menu.contains("Label(\"Suggest another\""))
        let sheet = try source("Cadence/Cadence/Features/Train/StrengthAddExerciseSheet.swift")
        #expect(sheet.contains("onSuggestAnother: request == nil ? nil : { suggestAnother() }"))
        let sheets = try source("Cadence/Cadence/Features/Train/SessionView+StrengthSheets.swift")
        let added = try chunk(sheets, from: "func handleStrengthAdded", to: "func presentStrengthAdd")
        #expect(!added.contains("strengthPlanPresented"))
        #expect(added.contains("strengthRestVisible = false"))
        #expect(added.contains("strengthFocusExerciseID = added?.id"))
    }

    // MARK: Cool-down

    @Test func plannedCooldownIsNeverRecordedAsDone() throws {
        let materialize = try source("Cadence/Cadence/Features/Home/HomeView+MaterializePlan.swift")
        #expect(!materialize.contains("session.cooldownSeconds ="))
        let actions = try source("Cadence/Cadence/Features/Train/SessionView+Actions.swift")
        #expect(actions.contains("func endWorkout(cooldownSeconds: Double = 0)"))
        #expect(actions.contains("session.cooldownSeconds = max(0, cooldownSeconds)"))
    }

    @Test func plannedCooldownLengthFollowsPlanThenSettingsThenFiveMinutes() {
        let defaults = UserDefaults(suiteName: "PlannedCooldown.\(UUID().uuidString)")!
        let store = PlannedCooldownStore(defaults: defaults)
        let session = UUID()
        #expect(store.offeredMinutes(sessionID: session, settingsMinutes: 0) == 5)
        #expect(store.offeredMinutes(sessionID: session, settingsMinutes: 7) == 7)
        store.save(minutes: 3, sessionID: session)
        #expect(store.offeredMinutes(sessionID: session, settingsMinutes: 7) == 3)
        #expect(store.offeredMinutes(sessionID: UUID(), settingsMinutes: 7) == 7)
    }

    @Test func finishingTheLastSetOffersACooldown() throws {
        let sheet = try source("Cadence/Cadence/Features/Train/WorkoutCompleteSheet.swift")
        #expect(sheet.contains("Cool down, then finish"))
        #expect(sheet.contains("workout.complete.coolDown"))
        let completion = try source("Cadence/Cadence/Features/Train/SessionView+WorkoutCompletion.swift")
        #expect(completion.contains("startCooldown()"))
    }
}
