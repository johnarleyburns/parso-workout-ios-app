import Foundation
import Testing
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
@testable import CadencePhoneFeatures

/// Field test 2026-12-25: goals and place on the start page, the route and goal
/// on the live screen, last-used heart rate, and a Home that does not jump.
struct LiveCardioRedesignTests {
    private func phone(_ path: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent("Cadence/Cadence/" + path), encoding: .utf8)
    }

    // MARK: Goals

    @Test func runnersAreOfferedFiveKUpToAMarathon() {
        let run = CardioGoalPreset.all(for: .run, unit: .miles)
        #expect(run.map(\.title) 
            == ["1 mi", "2 mi", "5K", "5 mi", "10K", "10 mi", "Half marathon", "20 mi", "Marathon"])
        #expect(run[2].meters == 5_000)
        #expect(CardioGoalPreset.all(for: .walk, unit: .kilometers).map(\.title) 
            == ["1 km", "2 km", "3 km", "5K", "8 km", "10K"])
        #expect(CardioGoalPreset.all(for: .cycle, unit: .miles).map(\.title) 
            == ["5 mi", "10 mi", "15 mi", "20 mi", "25 mi", "50 mi", "75 mi", "100 mi"])
    }

    @Test func everyGoalIsVisibleWithoutScrollingSideways() throws {
        let view = try phone("Features/Cardio/CardioPlaceAndGoalView.swift")
        #expect(view.contains("CadenceFlowLayout("))
        #expect(!view.contains("ScrollView"))
    }

    @Test func aCustomGoalIsNamedByItsDistance() {
        #expect(CardioGoalPreset.title(meters: 5_000, type: .run, unit: .miles) == "5K")
        #expect(CardioGoalPreset.title(meters: 8_000, type: .run, unit: .kilometers)
            == DistanceFormat.distance(8_000, unit: .kilometers))
    }

    @Test func goalProgressForecastsTheFinish() throws {
        let half = try #require(LiveGoalProgress(goalMeters: 5_000, coveredMeters: 2_500, movingSeconds: 750))
        #expect(half.fraction == 0.5)
        #expect(half.remainingMeters == 2_500)
        #expect(half.secondsLeft == 750)
        let start = try #require(LiveGoalProgress(goalMeters: 5_000, coveredMeters: 50, movingSeconds: 60))
        #expect(start.secondsLeft == nil)
        let done = try #require(LiveGoalProgress(goalMeters: 5_000, coveredMeters: 5_100, movingSeconds: 1_500))
        #expect(done.isReached && done.fraction == 1 && done.remainingMeters == 0 && done.secondsLeft == nil)
        #expect(LiveGoalProgress(goalMeters: nil, coveredMeters: 100, movingSeconds: 60) == nil)
    }

    @Test func aLongRouteStaysLightAndKeepsBothEnds() {
        let fixes = (0..<9_001).map { LocationFix(t: Double($0), lat: 30 + Double($0) / 100_000, lon: -97, elevation: 0, horizontalAccuracy: 5) }
        let drawn = LiveRoute.points(fixes)
        #expect(drawn.count <= 401)
        #expect(drawn.first == fixes.first && drawn.last == fixes.last)
        #expect(LiveRoute.points(Array(fixes.prefix(100))).count == 100)
    }

    @Test func theMapHoldsStillUntilTheRunnerNearsItsEdge() throws {
        func fix(_ lat: Double) -> LocationFix { LocationFix(t: 0, lat: lat, lon: -97, elevation: 0, horizontalAccuracy: 5) }
        let first = try #require(LiveRoute.frame(around: [fix(30)], current: nil))
        #expect(LiveRoute.frame(around: [fix(30), fix(30.001)], current: first) == first)
        let grown = try #require(LiveRoute.frame(around: [fix(30), fix(30.02)], current: first))
        #expect(grown != first)
        #expect(grown.latitudeSpan >= 0.02)
        #expect(LiveRoute.frame(around: [], current: nil) == nil)
    }

    @Test func goalCuesAreSpokenOnceEach() throws {
        var cues = try #require(GoalCueTracker(goalMeters: 5_000))
        let heard = [2_000.0, 2_510, 2_600, 5_001, 6_000].map { cues.update(distanceMeters: $0) }
        #expect(heard == [nil, .halfway, nil, .reached, nil])
        #expect(GoalCueTracker(goalMeters: nil) == nil)
        #expect(SplitCuePhrase.spoken(.reached, movingSeconds: 1_450).hasPrefix("Goal reached in"))
    }

    @Test func movingOnWhilePausedIsNoticedOnce() {
        func fix(_ meters: Double, accuracy: Double = 5) -> LocationFix {
            LocationFix(t: 0, lat: 30 + meters / 111_195, lon: -97, elevation: 0, horizontalAccuracy: accuracy)
        }
        var detector = PausedMovementDetector()
        let noticed = [fix(0), fix(60), fix(400, accuracy: 80), fix(120), fix(300)].map { detector.add($0) }
        #expect(noticed == [false, false, false, true, false])
        #expect(detector.hasMoved)
    }

    @Test func rideSpeedUsesTheRidersUnit() {
        let speed = CardioLiveMetricPresenter.metrics(
            type: .cycle, indoor: false, elapsed: 60, distanceMeters: 500, paceSecPerKm: nil,
            speedMetersPerSecond: 10, heartRateBPM: nil, splitSecPer500m: nil).first { $0.kind == .speed }
        #expect(speed?.value == DistanceFormat.speed(metersPerSecond: 10, unit: DistanceFormat.storedUnit()))
    }

    // MARK: Heart rate

    @Test func theSourceUsedLastTimeConnectsByItself() {
        func choice(_ last: HeartRateAutoConnect.Source?, strap: Bool = true, watch: Bool = true,
                    connected: Bool = false, busy: Bool = false) -> HeartRateAutoConnect.Source? {
            HeartRateAutoConnect.choice(last: last, hasSavedStrap: strap, watchAvailable: watch,
                                        strapConnected: connected, watchBusy: busy)
        }
        #expect(choice(.watch) == .watch)
        #expect(choice(.bluetooth) == .bluetooth)
        #expect(choice(nil) == .bluetooth)
        #expect(choice(nil, strap: false) == nil)
        #expect(choice(.watch, watch: false) == .bluetooth)
        #expect(choice(.watch, connected: true) == nil)
        #expect(choice(.bluetooth, busy: true) == nil)
    }

    @Test func theLastSourceIsRemembered() throws {
        let defaults = try #require(UserDefaults(suiteName: "hr-\(UUID().uuidString)"))
        #expect(HeartRateAutoConnect.last(defaults) == nil)
        HeartRateAutoConnect.remember(.watch, defaults)
        #expect(HeartRateAutoConnect.last(defaults) == .watch)
    }

    @Test func heartRateConnectsByItself() throws {
        #expect(try phone("Features/Shared/HRConnectView.swift").contains("HeartRateSources.automatic("))
        #expect(try phone("Features/Shared/HeartRateStartSection.swift").contains(".onAppear(perform: connectStrapIfChosen)"))
        for path in ["Features/Shared/HeartRateStartSection.swift", "Features/Shared/HRConnectView.swift"] {
            #expect(try phone(path).contains("HeartRateAutoConnect.remember("), "\(path)")
        }
    }

    // MARK: Screens

    @Test func placeAndGoalAreOnTheStartPageAndOutdoorsIsTheDefault() throws {
        for path in ["Features/Cardio/CardioGoalSheet.swift", "Features/Cardio/TimerCardioSetupView.swift"] {
            let view = try phone(path)
            let end = try #require(view.range(of: "private var rowsCard"))
            #expect(view[..<end.lowerBound].contains("CardioPlaceAndGoalView("), "\(path)")
            #expect(view.contains("_indoors = State(initialValue: !type.usesGPS)"), "\(path)")
        }
        // A suggested outdoor workout gets the same live screen as any other.
        #expect(try phone("Features/Cardio/TimerCardioSetupView.swift").contains("OutdoorCardioView("))
    }

    @Test func theLiveScreenShowsTheRouteAndTheGoalWithoutATap() throws {
        let live = try phone("Features/Cardio/OutdoorCardioView.swift")
        let shell = try #require(live.range(of: "private struct OutdoorCardioLiveScreen"))
        let sheet = try #require(live.range(of: ".sheet(isPresented: $showingRoute)"))
        let page = live[shell.upperBound..<sheet.lowerBound]
        #expect(page.contains("OutdoorRouteMapView("))
        #expect(page.contains("OutdoorGoalView("))
    }

    @Test func homeReservesTheRecommendationsHeight() throws {
        let cards = try phone("Features/Home/HomeRecommendedForYouCard.swift")
        #expect(cards.components(separatedBy: ".homeHeroReservedHeight()").count == 3)
        #expect(try phone("Features/Home/HomeTodayScheduleCard.swift").contains(".homeHeroReservedHeight()"))
        #expect(try phone("Features/Home/HomeRecommendAnotherWorkoutCard.swift")
            .components(separatedBy: ".homeSecondaryReservedHeight()").count == 3)
        let content = try phone("Features/Home/HomeView+Recommendation.swift")
        #expect(!content.contains("if recommendationState.recommendation != nil {\n                        homeRecommendAnotherWorkoutCard"))
    }

    @Test func pausingByAccidentIsHardAndNoticed() throws {
        let live = try phone("Features/Cardio/OutdoorCardioView.swift")
        #expect(live.contains("OutdoorUnlockBar"))
        #expect(try phone("Features/Cardio/CardioLiveRedesignViews.swift").contains("outdoor.lock"))
        #expect(live.contains("movedWhilePaused"))
        #expect(try phone("App/AppModel.swift").contains("onMovedWhilePaused"))
    }

    @Test func progressThisWeekColorsItsLabelsAndHasNoCircles() throws {
        let card = try phone("Features/Progress/ProgressWeeklyIntentCard.swift")
        #expect(!card.contains("Image(systemName:"))
        let title = try #require(card.range(of: "Text(title(for: row.kind))"))
        #expect(card[title.upperBound...].prefix(160).contains("WeeklyIntentRingsCard.ringColor("))
    }

    @Test func homeRemembersThatTodayHasAScheduledWorkout() throws {
        let defaults = try #require(UserDefaults(suiteName: "marker-\(UUID().uuidString)"))
        let today = Date(), tomorrow = today.addingTimeInterval(86_400)
        #expect(!HomeScheduleMarker.isScheduled(on: today, defaults: defaults))
        HomeScheduleMarker.record(true, on: today, defaults: defaults)
        #expect(HomeScheduleMarker.isScheduled(on: today, defaults: defaults))
        #expect(!HomeScheduleMarker.isScheduled(on: tomorrow, defaults: defaults))
        HomeScheduleMarker.record(false, on: today, defaults: defaults)
        #expect(!HomeScheduleMarker.isScheduled(on: today, defaults: defaults))
    }

    @Test func everyRingColorIsReadableAsText() {
        for role in [WeeklySetTintRole.red, .yellow, .lightGreen, .green] {
            for ring in [WeeklyActivityPalette.color(role, cardio: false), WeeklyActivityPalette.color(role, cardio: true),
                         WeeklyActivityPalette.yoga(role)] {
                #expect(1.05 / (ring.legibleOnLight.luminance + 0.05) >= 4.5)
                #expect((ring.legibleOnDark.luminance + 0.05) / 0.062 >= 4.5)
            }
        }
    }

    @Test func distanceAndRacesIsAPlainRowInTheSameList() throws {
        let progress = try phone("Features/Progress/ProgressView.swift")
        #expect(progress.contains("identifier: \"progress.endurance\""))
        #expect(!progress.contains("enduranceRow"))
        #expect(!(try phone("Features/Progress/ProgressView+Phase5.swift")).contains("best times, shoes"))
    }
}
