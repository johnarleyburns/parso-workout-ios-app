import Foundation
import Testing
import CadenceCore
import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// The 16 points of the field test on 2026-12-25, everything but the crash.
struct FieldTest20261225Tests {
    private func source(_ path: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    private func watch(_ name: String) throws -> String { try source("Cadence/Cadence Watch App Watch App/\(name)") }
    private func phone(_ name: String) throws -> String { try source("Cadence/Cadence/Features/\(name)") }

    // MARK: Get Ready

    @Test func getReadyIsTenSecondsAndMoreTimeAddsUp() {
        #expect(GetReadyCountdown.defaultSeconds == 10)
        #expect(WorkoutSettings.default.preWorkoutCountdown == 10)
        #expect(WorkoutSettings.cardioDefault.preWorkoutCountdown == 10)
        let start = Date(timeIntervalSince1970: 1_000)
        var countdown = GetReadyCountdown(seconds: 10, now: start)
        for second in 1...4 { countdown.tick(now: start.addingTimeInterval(Double(second))) }
        #expect(countdown.remaining == 6)
        countdown.addTime()
        countdown.addTime()
        #expect(countdown.remaining == 66)
        countdown.togglePause(now: start.addingTimeInterval(4))
        countdown.addTime()
        let counted = countdown.tick(now: start.addingTimeInterval(500))
        #expect(!counted)
        #expect(countdown.remaining == 96)
        countdown.togglePause(now: start.addingTimeInterval(500))
        countdown.tick(now: start.addingTimeInterval(501))
        #expect(countdown.remaining == 95)
        countdown.tick(now: start.addingTimeInterval(600))
        #expect(countdown.isOver)
    }

    // MARK: Watch goals

    @Test func aWatchGoalIsATimeOrADistance() {
        let distance = WorkoutConfigurationSpec(kind: .run, location: .outdoor, plannedDistanceMeters: 5_000)
        #expect(distance.goalProgress(elapsed: 9_999, distanceMeters: 2_500) == 0.5)
        #expect(distance.goalProgress(elapsed: 0, distanceMeters: 6_000) == 1)
        #expect(distance.distanceGoalTitle(type: .run, unit: .kilometers) == "5K")
        let time = WorkoutConfigurationSpec(kind: .run, plannedDurationSeconds: 1_800)
        #expect(time.goalProgress(elapsed: 900, distanceMeters: 0) == 0.5)
        #expect(time.distanceGoalTitle(type: .run, unit: .miles) == nil)
        let none = WorkoutConfigurationSpec(kind: .run)
        #expect(none.goalProgress(elapsed: 900, distanceMeters: 900) == nil)
        #expect(none.goalCues == nil)
    }

    @Test func aGoalOfEitherKindIsAnnouncedHalfwayAndWhenReached() throws {
        var distance = try #require(WorkoutConfigurationSpec(kind: .run, plannedDistanceMeters: 1_000).goalCues)
        let metersCues = [100.0, 500, 600, 1_000, 1_100].map { distance.update(distanceMeters: $0) }
        #expect(metersCues == [nil, .halfway, nil, .reached, nil])
        var time = try #require(WorkoutConfigurationSpec(kind: .walk, plannedDurationSeconds: 600).goalCues)
        let secondsCues = [299.0, 300, 600].map { time.update(distanceMeters: $0) }
        #expect(secondsCues == [nil, .halfway, .reached])
    }

    @Test func theWatchOffersAFewDistancesInThePersonsUnit() {
        #expect(CardioGoalPreset.short(for: .run, unit: .kilometers).map(\.meters) == [5_000, 10_000, 21_097.5, 42_195])
        #expect(CardioGoalPreset.short(for: .run, unit: .miles).map(\.meters) == [5_000, 10_000, 21_097.5, 42_195])
        #expect(CardioGoalPreset.short(for: .cycle, unit: .kilometers).map(\.meters) == [10_000, 20_000, 40_000, 100_000])
        #expect(CardioGoalPreset.short(for: .walk, unit: .miles).count == 4)
        #expect(!CardioGoalPreset.offersDistance(.boxing))
    }

    @Test func theFirstMetersOfARunCannotOverflowTheWatch() {
        #expect(DistanceFormat.wholePaceSeconds(3_000_000_000) == nil)
        #expect(DistanceFormat.wholePaceSeconds(.infinity) == nil)
        #expect(DistanceFormat.wholePaceSeconds(352.9) == 352)
        #expect(DistanceFormat.pace(secPerKm: 3e9, unit: .kilometers) == "—")
        #expect(DistanceFormat.swimPace(secPerKm: 3e11, yards: false) == "—")
        let row = CardioMetricsModel(kind: .rowing)
        row.updateElapsed(60)
        row.updateDistance(0.000_001)
        #expect(row.formatSplit() == "--")
    }

    @Test func theWatchCardioPreviewHasNoDetailsPage() throws {
        let setup = try watch("WatchCardioSetupView.swift") + watch("WatchCardioSetupView+Page.swift")
        #expect(!setup.contains("optionsSheet"))
        #expect(!setup.contains("Label(\"Details\""))
        #expect(setup.contains("plannedDistanceMeters: mode == .steady ? goalDistanceMeters : nil"))
        #expect(!setup.contains("safeAreaInset"), "Start scrolls with the page")
    }

    // MARK: Watch strength

    @Test func coachsPickOpensTheWorkoutPreviewItself() throws {
        let pick = try watch("WatchHomeSuggestedStrengthView.swift")
        #expect(pick.contains("WatchStrengthPreview(launch: launch, citationIDs: citationIDs)"))
        #expect(!pick.contains("Review lift"))
        let card = try phone("Home/HomeRecommendedForYouCard.swift")
        #expect(card.contains("if let onPreview { onPreview() } else { showDetails = true }"))
        #expect(try phone("Home/HomeView+SuggestedStrength.swift").contains("suggestedWorkoutPlan = plan"))
    }

    @Test func launchWorkNeverOutranksATap() throws {
        let app = try watch("Cadence_Watch_AppApp.swift")
        #expect(app.contains("Task.detached(priority: .background)"))
    }

    @Test func thePartnerButtonIsAsTallAsWeightAndReps() throws {
        let entry = try watch("WatchSetKeypadView.swift")
        #expect(entry.contains("height: fieldsHeight))"))
        #expect(entry.contains(".onGeometryChange(for: CGFloat.self) { $0.size.height }"))
    }

    @Test func partnersIsNeverASheetSoItsTitleSitsOnTheClockLine() throws {
        for name in ["WatchSetKeypadView.swift", "WatchStrengthPages.swift"] {
            let page = try watch(name)
            #expect(page.contains("WatchPartnersView(model: model) { showingPartners = false }"), "\(name)")
            #expect(!page.contains("NavigationStack { WatchPartnersView"), "\(name)")
        }
    }

    @Test func partnersListsEveryoneOnceAndCheckingNeverMovesARow() {
        let known = ["Ana", "ben", "Ana ", ""]
        #expect(WatchPartnerDirectory.roster(known: known, inWorkout: []) == ["Ana", "ben"])
        #expect(WatchPartnerDirectory.roster(known: known, inWorkout: ["Ben"]) == ["Ana", "ben"])
        #expect(WatchPartnerDirectory.roster(known: known, inWorkout: ["Cleo"]) == ["Ana", "ben", "Cleo"])
        #expect(WatchPartnerDirectory.roster(known: [], inWorkout: []).isEmpty)
    }

    // MARK: Phone

    @Test func endingAWorkoutNeverOffersToDiscardIt() throws {
        let bar = try phone("Cardio/CardioLiveRedesignViews.swift")
        #expect(!bar.contains("onDiscard"))
        #expect(!bar.contains("Discard"))
    }

    @Test func theRunSummaryShowsItsRoute() throws {
        let summary = try phone("Workout/CardioSummaryRedesign.swift")
        #expect(summary.contains("CardioSummaryRouteCard(route: data.route)"))
        #expect(summary.contains("filter { $0.id != .route }"))
    }

    @Test func thisWeekKeepsItsPlaceWhileItLoads() throws {
        let progress = try phone("Progress/ProgressView+WeeklyProgress.swift")
        #expect(progress.contains(".redacted(reason: isReady ? [] : .placeholder)"))
        #expect(!progress.contains("if let display = progressWeeklyDisplay"))
    }

    // MARK: Triathlon

    private func race() -> MultisportRace {
        var race = MultisportRace(kind: .triathlon, poolLengthMeters: 25)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        for (offset, length, meters) in [(0.0, 720.0, 750.0), (800, 2_400, 20_000), (3_260, 1_500, 5_000)] {
            race.beginLeg(at: start.addingTimeInterval(offset))
            race.finishLeg(at: start.addingTimeInterval(offset + length), meters: meters)
        }
        return race
    }

    @Test func aTriathlonIsSwimT1BikeT2RunAndATotal() {
        let race = race()
        #expect(race.isFinished)
        #expect(race.legs.map(\.type) == [.swim, .cycle, .run])
        let changes = race.result.rows.compactMap { row -> TimeInterval? in
            if case .transition(_, let seconds) = row { return seconds }
            return nil
        }
        #expect(changes == [80, 60])
        #expect(race.result.totalSeconds == 4_760)
    }

    @Test func distanceAndRacesCountsATriathlonAsOneResult() {
        let race = race()
        let entry = EnduranceRace(id: race.id, firstWorkoutID: UUID(), result: race.result)
        #expect(entry.meters == 25_750)
        #expect(entry.breakdown.contains("T1 1:20"))
        #expect(entry.breakdown.contains("T2 1:00"))
        let total = DistanceTotals.series([entry.entry], period: .week, now: entry.start.addingTimeInterval(5_000)).last
        #expect(total?.meters == 25_750)
        #expect(total?.count == 1)
        #expect(total?.movingSeconds == 4_760)
    }

    @Test func thePhoneOffersTriathlonInCardioAndAsASport() throws {
        #expect(try phone("Home/CardioTypePickerView.swift").contains("RaceSetupView(onStart: onRace)"))
        #expect(try phone("Home/HomeView+Dashboard.swift").contains("RaceRecordView(setup: $0"))
        let session = try phone("Cardio/RaceRecordView+Session.swift")
        #expect(session.contains("race.finishLeg(at: summary.end"))
        #expect(session.contains("multisport: race.reference"))
        #expect(try phone("Endurance/EnduranceView.swift").contains("MultisportResult.name(.triathlon)"))
    }
}
