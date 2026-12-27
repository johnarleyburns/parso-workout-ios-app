import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures
import CadenceWorkoutFeatures
import Foundation
import Testing

/// Field test 2026-12-26: one planner for the phone card and Coach's Pick, no
/// Cancel on Get Ready, and heart rate on the start pages themselves.
@MainActor struct FieldTest20261226Tests {
    private func text(_ path: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    private func phone(_ path: String) throws -> String { try text("Cadence/Cadence/Features/\(path).swift") }

    // MARK: Recommended for You is the coach's workout

    private let movements = ["Back Squat", "Bench Press", "Barbell Row", "Overhead Press",
                             "Back Extension", "Dumbbell Curl", "Standing Calf Raise", "Plank"]

    private func coach(_ names: [String]) -> WorkoutPlan {
        WorkoutPlan(id: "coach", name: "Lift", source: .coachSuggested, scheme: .strength,
                    items: names.enumerated().map { PlanItem(id: $0.offset, movement: $0.element, reps: 8, targetSets: 3) })
    }

    private func recommend(_ plan: WorkoutPlan?) -> HomeRecommendation {
        HomeRecommendationEngine.recommend(input: HomeRecommendationInput(
            weeklySetsByMuscle: Dictionary(uniqueKeysWithValues: MuscleGroup.allCases.map { ($0, $0 == .lowerBack ? 0 : 6) }),
            trackedMuscles: Set(MuscleGroup.allCases), weeklySetsGoal: 12,
            now: Date(timeIntervalSince1970: 1_798_300_000), enabledGoals: [.strength], coachPlan: plan))
    }

    @Test func theCardOffersTheWholeCoachWorkout() {
        let pick = recommend(coach(movements))
        #expect(pick.exerciseNames == Set(movements))
        #expect(pick.title == "Coach's Pick")
        #expect(pick.sets == 24)
        #expect(pick.primaryMuscle == .lowerBack)
    }

    @Test func theReasonNamesOnlyExercisesThatTrainTheShortMuscle() {
        #expect(recommend(coach(movements)).reason.contains("Back Extension targets the gap"))
        // Nothing here trains the lower back, so the card speaks of one it does train.
        let curls = recommend(coach(["Dumbbell Curl"]))
        #expect(curls.primaryMuscle == .biceps)
        #expect(curls.reason.contains("Dumbbell Curl"))
    }

    @Test func aNewAthleteStillGetsARecommendation() {
        #expect(!recommend(nil).exerciseNames.isEmpty)
    }

    @Test func homeUsesTheCoachPlanner() throws {
        #expect(try phone("Home/HomeView+Recommendation").contains("coachPlan: HomeCoachPlan.make("))
        #expect(try text("CadenceCore/Sources/CadencePhoneFeatures/HomeCoachPlan.swift")
            .contains("CoachSuggestionService.generate("))
        #expect(try text("CadenceCore/Sources/CadenceWorkoutFeatures/WatchMesocycleInputBuilder.swift")
            .contains("CoachSuggestionService.generate("))
    }

    // MARK: Watch and Get Ready

    @Test func watchViewsButtonIsAboveStart() throws {
        let page = try text("Cadence/Cadence Watch App Watch App/WatchCardioSetupView+Page.swift")
        let views = try #require(page.range(of: "watch.cardio.workoutViews"))
        let start = try #require(page.range(of: "startButton(title: buttonTitle)"))
        #expect(views.lowerBound < start.lowerBound)
    }

    @Test func getReadyHasNoCancel() throws {
        let view = try phone("Home/PreWorkoutCountdownView")
        #expect(!view.contains("Cancel"))
        #expect(view.contains("countdown.skip"))
    }

    // MARK: Heart rate on the start pages

    @Test func intensityDefaults() {
        #expect(HeartRateStart.defaultIntensity(for: .run) == .vigorous)
        for type in CardioType.allCases where type != .run {
            #expect(HeartRateStart.defaultIntensity(for: type) == .moderate, "\(type)")
        }
        #expect(HeartRateStart.defaultIntensity(for: nil) == .moderate)
    }

    @Test func theSourceUsedLastIsOffered() {
        #expect(HeartRateStart.source(last: .watch, hasSavedStrap: true, watchAvailable: true) == .watch)
        #expect(HeartRateStart.source(last: .bluetooth, hasSavedStrap: true, watchAvailable: true) == .bluetooth)
        #expect(HeartRateStart.source(last: nil, hasSavedStrap: true, watchAvailable: true) == .bluetooth)
        #expect(HeartRateStart.source(last: nil, hasSavedStrap: false, watchAvailable: true) == .watch)
        #expect(!HeartRateStart.isUsable(.watch, hasStrap: true, watchAvailable: false))
        #expect(!HeartRateStart.isUsable(.bluetooth, hasStrap: false, watchAvailable: true))
    }

    @Test func aChoiceLastsUntilItsWorkoutStartsAndNoLonger() {
        let (first, second) = (UUID(), UUID())
        var choice = HeartRateStartChoice()
        choice.open(page: first, type: .run)
        choice.intensity = .moderate
        choice.commit()
        var stopsWatch = choice.close(page: first)
        #expect(!stopsWatch)
        let (picked, afterwards) = (choice.take(for: .run), choice.take(for: .run))
        #expect(picked == .moderate)
        #expect(afterwards == .vigorous)

        choice.open(page: first, type: .walk)
        choice.watchRequested = true
        choice.open(page: second, type: .run)
        stopsWatch = choice.close(page: first)
        #expect(!stopsWatch)
        #expect(choice.watchRequested)
        #expect(choice.intensity == .vigorous)
        stopsWatch = choice.close(page: second)
        #expect(stopsWatch)
        #expect(choice == HeartRateStartChoice())
    }

    @Test func heartRateIsOnUntilItIsTurnedOffHere() {
        let defaults = InMemoryDefaultsStore()
        defaults.set(false, forKey: "settings.useHRMonitoring")
        let settings = AppSettings(storage: defaults)
        #expect(settings.useHRMonitoring)
        settings.useHRMonitoring = false
        #expect(!AppSettings(storage: defaults).useHRMonitoring)
    }

    @Test func everyStartPageHasTheSectionAboveStart() throws {
        let pages = [("Cardio/CardioGoalSheet", "cardioStart.start\""), ("Cardio/TimerCardioSetupView", "timerCardio.start\""),
                     ("Cardio/SwimRecordView", "swim.start\""), ("Cardio/RaceSetupView", "race.start\""),
                     ("Cardio/CardioLogViews", "otherCardio.start\""), ("Intervals/IntervalSetupView", "interval.start\""),
                     ("Home/WorkoutPlanEditor", "sendToWatchButton }"), ("Home/WorkoutPlanEditor+Volume", "saveAndStart()\n            }\n            .disabled"),
                     ("Library/RoutineDetailView", "routine.start\""), ("Home/RepSchemePicker", "customRep.start\""),
                     ("Home/WorkoutForYouModalityView", "suggestedCardio.start\"")]
        for (path, start) in pages {
            let page = try phone(path)
            let section = try #require(page.range(of: "HeartRateStartSection("), "\(path)")
            let button = try #require(page.range(of: start), "\(path)")
            #expect(section.lowerBound < button.lowerBound, "\(path)")
            #expect(path.hasSuffix("+Volume") || page.contains(".heartRateStartPage("), "\(path)")
            #expect(path.hasSuffix("+Volume") || page.contains("heartRateStart.commit()"), "\(path)")
        }
    }

    /// The section scrolls behind a pinned Start, which needs a solid bar.
    @Test func pinnedStartHidesWhatScrollsBehindIt() throws {
        for path in ["Cardio/CardioGoalSheet", "Cardio/TimerCardioSetupView", "Cardio/RaceSetupView",
                     "Intervals/IntervalSetupView", "Library/RoutineDetailView"] {
            #expect(try phone(path).contains("CadenceBottomBar {"), "\(path)")
        }
    }

    @Test func theSectionHasNoContinueOrCancel() throws {
        let section = try phone("Shared/HeartRateStartSection")
        #expect(!section.contains("\"Continue"))
        #expect(!section.contains("\"Cancel"))
        #expect(section.contains("Toggle(\"Use heart rate\", isOn: $settings.useHRMonitoring)"))
        #expect(try phone("Home/HomeView+Launch").contains("HeartRateSources.start(kind.cardioType"))
    }

    @Test func theIntensityStandsInWhenNoHeartRateArrives() throws {
        let section = try phone("Shared/HeartRateStartSection")
        let note = try #require(section.range(of: "note(\"Used if heart rate is unavailable\")"))
        let choice = try #require(section.range(of: "title: \"Moderate\""))
        #expect(note.lowerBound < choice.lowerBound)
        #expect(!section.contains("!isUsable { intensity }"))
        // The choice goes along with a connected source too; measured readings win.
        #expect(try phone("Shared/HeartRateSources").contains("return (true, intensity)"))
        #expect(try phone("Cardio/RaceRecordView+Session").contains("estimatedIntensity, summary.movingHRSamples.isEmpty"))
    }

    /// iOS sends no ticks to an app in the background, so countdowns follow the clock.
    @Test func leavingTheAppDoesNotPauseACountdown() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        var ready = GetReadyCountdown(seconds: 10, now: start)
        ready.tick(now: start.addingTimeInterval(2))
        #expect(ready.remaining == 8)
        ready.tick(now: start.addingTimeInterval(7))
        #expect(ready.remaining == 3)
        ready.tick(now: start.addingTimeInterval(60))
        #expect(ready.isOver)
        let view = try phone("Home/PreWorkoutCountdownView")
        #expect(view.contains("background.begin()"))
        #expect(try !phone("Yoga/YogaRoutinePlayerView").contains("if phase == .active"))
    }

    /// Opening the Watch app begins a workout there, so a page that only opens must not do it.
    @Test func openingAPageNeverStartsTheWatch() throws {
        let section = try phone("Shared/HeartRateStartSection")
        let start = try #require(section.range(of: "private func connectStrapIfChosen()"))
        let end = try #require(section.range(of: "private func pick("))
        #expect(!section[start.lowerBound..<end.lowerBound].contains("connectWatch"))
    }
}

/// Recent above Start, heart rate digits on the Watch, and elevation.
@MainActor struct RecentAndElevationTests {
    private let now = Date(timeIntervalSince1970: 1_798_300_000)
    private func text(_ path: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    private func ago(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    @Test func recentListsFourDifferentWorkoutsNewestFirst() {
        let first = UUID()
        let items = HomeRecentPresenter.latest([
            HomeRecentPresenter.strength(id: UUID(), title: "Upper Body", exercises: [], date: ago(9)),
            HomeRecentPresenter.strength(id: first, title: "upper body ", exercises: [], date: ago(1)),
            HomeRecentPresenter.cardio(.init(type: .run, goalMeters: 5_000), date: ago(2)),
            HomeRecentPresenter.cardio(.init(type: .run), date: ago(4)),
            HomeRecentPresenter.yoga(routineID: "sun", title: "Sun Salutation", date: ago(3)),
            HomeRecentPresenter.cardio(.init(type: .walk), date: ago(5)),
            HomeRecentPresenter.cardio(.init(type: .cycle), date: ago(6))
        ], now: now)
        #expect(items.map(\.title) == ["upper body", "Run", "Sun Salutation", "Walk"])
        #expect(items[0].target == .strength(first))
        #expect(items[1].target == .cardio(.init(type: .run, goalMeters: 5_000)))
    }

    @Test func recentIsEmptyAfterTwelveWeeks() {
        let old = HomeRecentPresenter.cardio(.init(type: .run), date: ago(85))
        let kept = HomeRecentPresenter.cardio(.init(type: .walk), date: ago(83))
        #expect(HomeRecentPresenter.latest([old], now: now).isEmpty)
        #expect(HomeRecentPresenter.latest([old, kept], now: now) == [kept])
    }

    @Test func intervalsOpenWithTheSameIntervals() throws {
        let known = try #require(IntervalProtocolCatalog.all.first)
        let summary = IntervalSummary.from(plan: known.plan, elapsed: known.plan.totalDuration)
        #expect(CardioStartPreset.plan(for: summary) == known.plan)
        let own = IntervalPlan.custom(name: "Hills", warmup: 60, rounds: 5, work: 45, rest: 75, cooldown: 0)
        #expect(CardioStartPreset.plan(for: .from(plan: own, elapsed: own.totalDuration)) == own)
        #expect(CardioStartPreset(type: .run, intervalPlan: own).mode == .intervals)
    }

    @Test func recentStandsAboveStartWithTheSameTiles() throws {
        let page = try text("Cadence/Cadence/Features/Home/HomeView+DashboardScroll.swift")
        let recent = try #require(page.range(of: "HomeRecentSection("))
        let start = try #require(page.range(of: "workoutStartControls"))
        #expect(recent.lowerBound < start.lowerBound)
        for file in ["HomeRecentSection", "HomeWorkoutStartControls"] {
            let source = try text("Cadence/Cadence/Features/Home/\(file).swift")
            #expect(source.contains("HomeStartTile(title:"), "\(file)")
            #expect(source.contains("HomeStartSectionTitle(title:"), "\(file)")
        }
    }

    @Test func watchHeartRateNeverWraps() throws {
        let root = "Cadence/Cadence Watch App Watch App/"
        let faces = try text(root + "WatchCardioMetricFaces.swift")
        let number = try #require(faces.range(of: "struct WatchHeartRateNumber"))
        #expect(faces[number.lowerBound...].contains(".lineLimit(1)\n        .fixedSize()"))
        #expect(!faces.contains("Text(bpm).monospacedDigit()"))
        #expect(try text(root + "WatchCardioDetailFaces.swift").contains("WatchHeartRateNumber("))
    }

    private func route(_ heights: [Double]) -> [LocationFix] {
        heights.enumerated().map { LocationFix(t: Double($0.offset), lat: 30, lon: -97, elevation: $0.element) }
    }

    @Test func climbAndDescentAreBothMeasured() throws {
        let up = (0...50).map { 100 + Double($0) }, down = (1...30).map { 150 - Double($0) }
        let change = try #require(ElevationChange.along(route(up + down)))
        #expect(abs(change.gain - 48) < 3)
        #expect(abs((change.loss ?? 0) - 28) < 3)
        #expect(ElevationChange(gain: 10, loss: 4).text(unit: .kilometers) == "↑ 10 m  ↓ 4 m")
    }

    @Test func aLateFirstHeightIsNotAMountain() throws {
        let change = try #require(ElevationChange.along(route([0, 0, 0] + Array(repeating: 150, count: 20))))
        #expect(change == ElevationChange(gain: 0, loss: 0))
        #expect(ElevationChange.along(route([0, 0, 0])) == nil)
    }

    @Test func elevationShowsLiveAndAfterwardsOnBothDevices() throws {
        let root = "Cadence/Cadence Watch App Watch App/"
        #expect(try text("Cadence/Cadence/Features/Cardio/OutdoorCardioView.swift").contains("outdoor.elevation"))
        #expect(try text("Cadence/Cadence/Features/Workout/WorkoutSummaryView+Strength.swift").contains("summary.metric.elevation"))
        #expect(try text(root + "WatchCardioMetricFaces.swift").contains("watch.cardio.elevation"))
        #expect(try text(root + "WatchCardioSummaryView.swift").contains("metrics.elevationText"))
        #expect(try text(root + "WatchCardioSessionView.swift").contains("route.elevation()"))
    }

    // MARK: Laps and the map

    @Test func lapsNeverReplaceTheNormalNumbers() throws {
        let faces = try text("Cadence/Cadence Watch App Watch App/WatchCardioDetailFaces.swift")
        let start = try #require(faces.range(of: "struct WatchCardioLapsFace"))
        let laps = faces[start.upperBound...].prefix(900)
        #expect(laps.contains("WatchCardioOverviewFace("))
        #expect(!laps.contains("WatchMetricText("))
    }

    @Test func aNudgedCrownNeverHidesTheNormalNumbers() throws {
        let live = try text("Cadence/Cadence Watch App Watch App/WatchCardioView.swift")
        #expect(live.contains("sensitivity: .low"))
        #expect(live.contains("guard isShowing, !isLuminanceReduced else { return showFirstFace() }"))
        #expect(live.contains(".onChange(of: isLuminanceReduced) { _, _ in showFirstFace() }"))
        #expect(live.contains(".onChange(of: scenePhase) { _, _ in showFirstFace() }"))
        #expect(try text("Cadence/Cadence Watch App Watch App/WatchCardioSessionView.swift")
            .contains("isShowing: page == .metrics"))
    }

    // MARK: Pause after an hour

    @Test func pauseAnswersBeforeHealthConfirms() {
        var intent = WatchPauseIntent()
        #expect(!intent.isPaused(sessionIsPaused: false))
        intent.request(pause: true)
        #expect(intent.isPaused(sessionIsPaused: false))
        var open = intent.confirmed(paused: true)
        #expect(open == nil && intent.wantsPause == nil)
        // Resumed before Health had even paused: the resume is still carried out.
        intent.request(pause: true)
        intent.request(pause: false)
        open = intent.confirmed(paused: true)
        #expect(open == false)
        #expect(!intent.isPaused(sessionIsPaused: true))
        open = intent.confirmed(paused: false)
        #expect(open == nil && intent.wantsPause == nil)
    }

    @Test func theInactivityRecordIsReadFromDiskOnce() {
        let defaults = InMemoryDefaultsStore()
        let store = UserDefaultsWatchCardioInactivityStore(defaults: defaults)
        let tracker = WatchCardioInactivityTracker(store: store)
        tracker.begin(type: .walk, profile: .outdoor, ownsSession: true, now: Date(timeIntervalSince1970: 1_000))
        // Still written every time, so a restarted app finds it.
        #expect(UserDefaultsWatchCardioInactivityStore(defaults: defaults).load() == store.load())
        defaults.removeObject(forKey: "watch.cardioInactivity.record")
        #expect(store.load() != nil)
        tracker.clear()
        #expect(store.load() == nil)
    }

    @Test func longWatchWorkoutsStayLight() throws {
        let root = "Cadence/Cadence Watch App Watch App/"
        for file in ["WatchStrengthPages", "WatchCardioDetailFaces"] {
            let view = try text(root + file + ".swift")
            #expect(view.contains("WatchLiveHeartTrace("), "\(file)")
            #expect(!view.contains("currentHRSamplesForSummary"), "\(file)")
        }
        #expect(try text(root + "WatchCardioSessionView.swift").contains("WatchHeartPage(isShowing: page == .heart)"))
        for page in ["WatchCardioSessionView", "WatchIntervalView"] {
            #expect(try text(root + page + ".swift").contains("prepare([.paused, .resumed]"), "\(page)")
        }
    }

    @Test func everyLiveOutdoorMapMovesAndZooms() throws {
        let features = "Cadence/Cadence/Features/"
        for path in ["Cardio/OutdoorCardioView", "Cardio/RaceRecordView", "Intervals/IntervalRoutePanel"] {
            #expect(try text(features + path + ".swift").contains("OutdoorRouteCard("), "\(path)")
        }
        let map = try text(features + "Cardio/OutdoorLiveViews.swift")
        #expect(map.contains("interactionModes: isLarge ? .all : [.pan, .zoom]"))
        // The map stops following once it was moved, until the location button.
        let watch = try text("Cadence/Cadence Watch App Watch App/WatchRoutePage.swift")
        for source in [map, watch] {
            #expect(source.contains("position.positionedByUser || position.followsUserLocation"))
            #expect(source.contains("MapUserLocationButton()"))
        }
        #expect(watch.contains(".onTapGesture"))
        #expect(watch.contains("WatchRouteMap(isActive: isExploring, isInteractive: true)"))
        for page in ["WatchCardioSessionView", "WatchIntervalView"] {
            #expect(try text("Cadence/Cadence Watch App Watch App/\(page).swift").contains("WatchRoutePage("))
        }
    }
}

/// Moderate or Vigorous on a strength workout is credited when it ends.
@Suite(.serialized) @MainActor struct StrengthIntensityEstimateTests {
    private func finished(_ setup: (WorkoutSession, InMemoryDefaultsStore) -> Void) -> WorkoutSession {
        let defaults = InMemoryDefaultsStore()
        let start = Date(timeIntervalSince1970: 1_798_300_000)
        let session = WorkoutSession(title: "Lift", date: start)
        setup(session, defaults)
        let active = ActiveWorkoutModel(defaults: defaults)
        #expect(active.startStrength(session, now: start))
        active.endStrength(now: start.addingTimeInterval(2_400))
        return session
    }

    @Test func itIsCreditedForTheWholeWorkout() {
        let session = finished { StrengthIntensityEstimate.set(.moderate, for: $0.id, defaults: $1) }
        #expect(session.intensitySummary?.moderateDuration == 2_400)
        #expect(session.intensitySummary?.method == .estimatedIntensity)
    }

    @Test func measuredHeartRateWins() {
        let session = finished { session, defaults in
            session.hrSamplePoints = [HRSamplePoint(t: 0, bpm: 120)]
            StrengthIntensityEstimate.set(.vigorous, for: session.id, defaults: defaults)
        }
        #expect(session.intensitySummary == nil)
    }

    @Test func anotherWorkoutsChoiceIsIgnored() {
        let session = finished { StrengthIntensityEstimate.set(.vigorous, for: UUID(), defaults: $1) }
        #expect(session.intensitySummary == nil)
    }
}
