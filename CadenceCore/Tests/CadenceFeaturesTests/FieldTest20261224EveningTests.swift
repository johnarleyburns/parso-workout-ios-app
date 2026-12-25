import Foundation
import Testing
import CadenceCore
import CadencePhoneFeatures
@testable import CadenceWorkoutFeatures

/// Third field test of 2026-12-24.
struct FieldTest20261224EveningTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func phone(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Cadence/Cadence/\(path)"), encoding: .utf8)
    }

    // MARK: Heart rate reaches the workout

    @Test func aLeftoverCardioRecordNeverOwnsTheWatchHeartRate() {
        let id = UUID()
        func owned(finished: Bool = false, recorder: Bool = true, inUse: Bool = true) -> UUID? {
            WatchHRMirrorRouting.ownedCardioSessionID(id, isFinished: finished, hasRecorder: recorder,
                                                      isInUse: inUse)
        }
        #expect(owned() == id)
        #expect(owned(finished: true) == nil)
        #expect(owned(recorder: false) == nil, "restored after a relaunch")
        #expect(owned(inUse: false) == nil, "its screen is gone")
    }

    @MainActor
    @Test func aLinkMadeForAnotherWorkoutIsRequestedAgain() {
        let relay = WatchHRRelay()
        let id = UUID()
        relay.begin(requestID: id, now: now)
        #expect(relay.receive(bpm: 90, requestID: id, now: now))
        #expect(relay.connectAction(requestedType: "strength", currentType: "strength", now: now) == .wait)
        #expect(relay.connectAction(requestedType: "strength", currentType: "strength",
                                    belongsToWorkout: false, now: now) == .start)
    }

    @MainActor
    @Test func aBriefQuietSpellDoesNotDropTheWatchOnContinue() {
        let relay = WatchHRRelay()
        #expect(!relay.holdsRequest)
        let id = UUID()
        relay.begin(requestID: id, now: now)
        #expect(relay.holdsRequest)
        #expect(relay.receive(bpm: 90, requestID: id, now: now))
        #expect(relay.freshBPM(at: now.addingTimeInterval(60)) == nil)
        #expect(relay.holdsRequest)
        let quiet = PreWorkoutHRState(watchBPM: nil, strapConnected: false, watchRequested: true,
                                      relayBusy: relay.holdsRequest)
        #expect(!PreWorkoutHRPresenter.stopsWatchOnContinue(quiet))
        #expect(PreWorkoutHRPresenter.continueAction(quiet) == .watch)
        relay.timeout()
        #expect(!relay.holdsRequest)
    }

    @Test func endingAnOldWorkoutLeavesTheCurrentOnesWatchAlone() {
        let current = UUID(), old = UUID()
        var link = WatchHRConnection()
        #expect(!link.isCapturing(otherThan: old))
        link.start(.init(phoneSessionID: current, requestID: UUID()), now: now)
        #expect(link.isCapturing(otherThan: old))
        #expect(!link.isCapturing(otherThan: current))
        link.end()
        #expect(!link.isCapturing(otherThan: old))
    }

    @MainActor
    @Test func theSameReadingByTwoRoutesIsRecordedOnce() {
        let session = WorkoutSession(date: now)
        let recorder = PhoneStrengthHeartRateRecorder(session: session, save: {})
        let reading = HeartRateObservation(source: .watchHealthKit, observedAt: now.addingTimeInterval(10), bpm: 100)
        #expect(recorder.record(reading, now: now.addingTimeInterval(11)) == .accepted)
        #expect(recorder.record(reading, now: now.addingTimeInterval(12)) == .duplicate)
        #expect(recorder.snapshot.count == 1)
    }

    @Test func theAppUsesTheseRules() throws {
        let model = try phone("App/AppModel.swift")
        #expect(model.contains("cardio: livePhoneCardioSessionID)"))
        #expect(model.contains("currentPhoneWorkoutSessionID == nil ? reserveWatchPreflight() : nil"))
        #expect(model.contains("belongsToWorkout: belongs)"))
        #expect(model.contains("guard !watchHRConnection.isCapturing(otherThan: sessionID) else { return }"))
        let mirrored = try #require(model.range(of: "func handleMirroredHeartRate"))
        #expect(model[mirrored.lowerBound...].prefix(1_800).contains("recordWatchReading("))
        let cardio = try phone("App/AppModel+PhoneCardio.swift")
        #expect(cardio.contains("stopWatchWorkout(forPhoneSessionID: sessionID)"))
        #expect(!cardio.contains("stopWatchWorkout()"))
        let leaves = try phone("Features/Shared/PreWorkoutHRLeaves.swift")
        #expect(leaves.contains("relayBusy: model.watchHRRelay.holdsRequest"))
    }

    // MARK: Screens

    @Test func connectRowsStartWithTheirName() throws {
        let leaves = try phone("Features/Shared/PreWorkoutHRLeaves.swift")
        let card = try #require(leaves.range(of: "private struct HRSourceCard"))
        let body = String(leaves[card.lowerBound...])
        let title = try #require(body.range(of: "Text(title)"))
        let icon = try #require(body.range(of: "Image(systemName: icon)"))
        #expect(title.lowerBound < icon.lowerBound)
        let gate = try phone("Features/Shared/PreWorkoutHRView.swift")
        #expect(gate.contains(".padding(.horizontal, CadenceTheme.cardInset)"))
    }

    @Test func yogaHasThreeEqualFloatingButtonsAndNoOthers() throws {
        let player = try phone("Features/Yoga/YogaRoutinePlayerView.swift")
        for part in ["backward.fill", "pause.fill", "play.fill", "forward.fill",
                     "yoga.back", "yoga.pause", "yoga.skip", "cadenceGlassBackground("] {
            #expect(player.contains(part))
        }
        #expect(player.contains(".frame(maxWidth: .infinity, minHeight: CadenceTheme.primaryButtonHeight)"))
        #expect(player.contains(".accessibilityLabel(Text(label))"))
        #expect(!player.contains("CadenceBottomBar"))
        #expect(!player.contains("chip("))
    }

    @MainActor
    @Test func restSaysWhatItIsAndWhenItIsOver() throws {
        let rest = RestTimerModel()
        #expect(!rest.isOver)
        rest.start(seconds: 1)
        #expect(!rest.isOver)
        rest.tick()
        #expect(rest.isOver)
        rest.start(seconds: 30)
        #expect(!rest.isOver)
        #expect(try phone("Features/Train/StrengthRestSurface.swift")
            .contains("Text(rest.isOver ? \"Rest over!\" : \"Rest\")"))
    }

    @Test func platesAreOfferedForBarbellsAndSmithMachinesOnly() throws {
        for equipment in Equipment.allCases {
            let exercise = Exercise(name: "Test")
            exercise.equipmentValue = equipment
            #expect(exercise.usesBarbellPlates == [.barbell, .smith].contains(equipment))
            // A stored accounting mode does not turn a machine into a barbell.
            exercise.loadAccountingModeValue = .barbell
            #expect(exercise.usesBarbellPlates == [.barbell, .smith].contains(equipment))
        }
        #expect(try phone("Features/Train/SessionView+StrengthFocusLayout.swift")
            .contains("showsPlates: exercise.usesBarbellPlates"))
    }

    @Test func theBarIsLoadedTheSameOnBothEnds() {
        let layout = BarbellDiagramLayout(perSide: [2.5, 45, 25], unit: .pounds, width: 300)
        #expect(layout.right.map(\.diameter) == [1, 0.7, 0.32], "heaviest against the collar")
        #expect(layout.left == Array(layout.right.reversed()))
        #expect(BarbellDiagramLayout(perSide: [], unit: .kilograms, width: 300).left.isEmpty)
        // A very heavy bar still fits its sleeve.
        let heavy = BarbellDiagramLayout(perSide: Array(repeating: 20, count: 12), unit: .kilograms, width: 300)
        let used = heavy.right.reduce(0) { $0 + $1.thickness + BarbellDiagramLayout.gap }
        #expect(used < heavy.sleeveWidth)
    }

    // MARK: Done today

    @Test func doneTodayListsEverythingFinishedTodayNewestFirst() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let noon = calendar.startOfDay(for: now).addingTimeInterval(12 * 3_600)
        let lift = WorkoutSession(title: "Push", date: noon.addingTimeInterval(-7_200))
        lift.endedAt = noon.addingTimeInterval(-3_600)
        let open = WorkoutSession(title: "Still going", date: noon.addingTimeInterval(-600))
        let walk = CardioWorkout(type: .walk, start: noon.addingTimeInterval(-1_800), end: noon.addingTimeInterval(-600))
        let old = CardioWorkout(type: .run, start: noon.addingTimeInterval(-90_000), end: noon.addingTimeInterval(-88_000))
        let flow = MindfulnessSession(kind: .yoga, start: noon.addingTimeInterval(-10_000),
                                      endedAt: noon.addingTimeInterval(-9_400), practiceSeconds: 600,
                                      routineTitle: "Morning Flow")
        let abandoned = MindfulnessSession(kind: .yoga, start: noon.addingTimeInterval(-500))
        let items = HomeDoneTodayPresenter.items(
            sessions: [open, lift], cardio: [old, walk], mindfulness: [abandoned, flow],
            now: noon, calendar: calendar, time: { _ in "T" })
        #expect(items.map(\.id) == [walk.id, lift.id, flow.id])
        #expect(items.map(\.kind) == [.cardio, .strength, .mindfulness])
        #expect(items[2].title == "Morning Flow")
        #expect(items[2].detail == "10 min · T")
    }

    @Test func oneWorkoutIsShownAndSeveralStartFolded() throws {
        let start = now
        func items(_ count: Int) -> [HomeDoneTodayPresenter.Item] {
            HomeDoneTodayPresenter.items(
                sessions: [], cardio: (0..<count).map { index in
                    CardioWorkout(type: .walk, start: start.addingTimeInterval(Double(index)),
                                  end: start.addingTimeInterval(600))
                }, mindfulness: [], now: start, time: { _ in "T" })
        }
        #expect(!HomeDoneTodayPresenter.isCollapsible(items(1)))
        #expect(HomeDoneTodayPresenter.visible(items(1), expanded: false).count == 1)
        #expect(HomeDoneTodayPresenter.isCollapsible(items(3)))
        #expect(HomeDoneTodayPresenter.visible(items(3), expanded: false).isEmpty)
        #expect(HomeDoneTodayPresenter.visible(items(3), expanded: true).count == 3)
        let section = try phone("Features/Home/HomeDoneTodaySection.swift")
        #expect(section.contains("@State private var expanded = false"))
        #expect(section.contains("home.doneToday.toggle"))
    }

    // MARK: Yoga summary

    @Test func aFinishedYogaSessionOpensItsOwnSummary() throws {
        let session = MindfulnessSession(
            kind: .yoga, start: now, endedAt: now.addingTimeInterval(700), plannedDurationSeconds: 601,
            practiceSeconds: 605, routineID: "gone", routineTitle: "Morning Flow",
            completedSteps: 4, totalSteps: 6)
        let summary = RedesignYogaPresenter.summary(session: session)
        #expect(summary.routineTitle == "Morning Flow")
        #expect(summary.metrics.map(\.value) == ["10:05", "4"])
        #expect(summary.rows.map(\.value) == ["4/6", "11 min"])
        #expect(try phone("Features/Home/HomeView+DashboardScroll.swift")
            .contains("case .mindfulness: path.append(HistorySummaryRoute.yoga(item.id))"))
        for file in ["Features/Home/HomeRouting.swift", "Features/Progress/ProgressView.swift"] {
            #expect(try phone(file).contains("YogaHistorySummaryView(sessionID: id)"))
        }
    }

    @Test func doneTodayClosesTheTodayPage() throws {
        let home = try phone("Features/Home/HomeView+DashboardScroll.swift")
        let column = try #require(home.range(of: "private var todayPrimaryColumn"))
        let body = String(home[column.lowerBound...])
        let date = try #require(body.range(of: "homeConditionsRow"))
        let done = try #require(body.range(of: "HomeDoneTodaySection("))
        let next = try #require(body.range(of: "homeTodayScheduleOrRecommendationContent"))
        let starts = try #require(body.range(of: "workoutStartControls"))
        #expect(date.lowerBound < next.lowerBound)
        #expect(next.lowerBound < starts.lowerBound)
        #expect(starts.lowerBound < done.lowerBound)
        #expect(try phone("Features/Home/HomeDoneTodaySection.swift").contains("if !items.isEmpty"))
    }

    @Test func theExtraWorkoutHasAShortName() throws {
        let card = try phone("Features/Home/HomeRecommendAnotherWorkoutCard.swift")
        #expect(card.contains("Text(\"Extra challenge\")"))
        #expect(!card.contains("optional extra workout"))
    }
}
