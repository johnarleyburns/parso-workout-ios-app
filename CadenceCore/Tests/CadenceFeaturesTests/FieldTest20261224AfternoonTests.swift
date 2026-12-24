import Foundation
import Testing
import CadenceCore
@testable import CadenceWorkoutFeatures

/// Second field test of 2026-12-24.
struct FieldTest20261224AfternoonTests {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
    private func phone(_ path: String) throws -> String { try source("Cadence/Cadence/Features/\(path)") }
    private func watch(_ name: String) throws -> String {
        try source("Cadence/Cadence Watch App Watch App/\(name)")
    }

    // MARK: Interval details

    private var plan: IntervalPlan {
        IntervalPlan(name: "Test", phases: [
            IntervalPhase(id: 0, kind: .warmup, duration: 60, label: "Warm Up"),
            IntervalPhase(id: 1, kind: .work, duration: 20, label: "Work"),
            IntervalPhase(id: 2, kind: .rest, duration: 10, label: "Rest"),
            IntervalPhase(id: 3, kind: .work, duration: 20, label: "Work"),
            IntervalPhase(id: 4, kind: .cooldown, duration: 60, label: "Cool Down")
        ])
    }

    @Test func detailsListEveryPhaseAsDoneCurrentOrRemaining() {
        let list = IntervalPhaseChecklist(plan: plan, currentIndex: 2)
        #expect(list.rows.map(\.title) == ["Warm Up", "Work 1/2", "Rest", "Work 2/2", "Cool Down"])
        #expect(list.rows.map(\.status) == [.done, .done, .current, .upcoming, .upcoming])
        #expect(list.doneCount == 2)
        #expect(list.currentRowID == 2)
        let finished = IntervalPhaseChecklist(plan: plan, currentIndex: nil)
        #expect(finished.doneCount == 5)
        #expect(finished.currentRowID == nil)
    }

    @Test func numberedBoxingRoundsAreNotNumberedTwice() {
        let boxing = IntervalPlan(name: "Boxing", phases: [
            IntervalPhase(id: 0, kind: .work, duration: 180, label: "Round 1"),
            IntervalPhase(id: 1, kind: .work, duration: 180, label: "Round 2")
        ])
        #expect(IntervalPhaseChecklist(plan: boxing, currentIndex: 0).rows.map(\.title) == ["Round 1", "Round 2"])
    }

    @Test func skippingMovesTheDetailsForward() {
        let runner = IntervalRunner(plan: plan)
        #expect(runner.currentPhaseIndex == 0)
        runner.skipPhase()
        #expect(runner.currentPhaseIndex == 1)
        #expect(IntervalPhaseChecklist(plan: plan, currentIndex: runner.currentPhaseIndex).rows[0].status == .done)
    }

    @Test func intervalControlsOfferSkipAndDetails() throws {
        let controls = try watch("WatchIntervalPhaseViews.swift")
        #expect(controls.contains("controlTile(\"Skip\""))
        #expect(controls.contains("controlTile(\"Details\""))
        #expect(!controls.contains("Skip phase"))
        #expect(!controls.contains("addMinute"))
        #expect(try watch("WatchIntervalView.swift").contains("WatchIntervalDetailsView(plan: plan, runner: runner)"))
    }

    // MARK: Watch spacing

    @Test func weekRingsHaveTheSameSpaceAboveAndBelow() throws {
        let week = try watch("WatchWeekView.swift")
        #expect(week.contains("VStack(spacing: Self.ringGap)"))
        #expect(week.contains(".padding(.top, Self.ringGap)"))
        #expect(week.contains(".frame(width: side * 1.11, height: side * 1.11)"))
    }

    @Test func steadyCardioControlsClearTheTopRow() throws {
        #expect(try watch("WatchCardioControlsView.swift").contains(".padding(.top, 12)"))
    }

    // MARK: Phone

    @Test func weatherStaysOnOneLine() throws {
        let row = try phone("Home/HomeView+WeatherDate.swift")
        #expect(row.contains("ViewThatFits(in: .horizontal)"))
        #expect(row.contains(".lineLimit(1)"))
    }

    @Test func routinesOpenConnectHeartRateBeforeTheWorkout() throws {
        let file = try phone("Home/HomeView+QuickLift.swift")
        let start = try #require(file.range(of: "func startQuickLift(plan:"))
        let launch = try #require(file.range(of: "func launchQuickLift("))
        let choose = String(file[start.lowerBound..<launch.lowerBound])
        #expect(choose.contains("hrGateKind = .quickLift(editable, effectiveLadder)"))
        #expect(!choose.contains("startStrengthAfterLease"))
        #expect(try phone("Home/HomeView+Launch.swift").contains("launchQuickLift(plan, effectiveLadder: ladder)"))
    }

    @Test func cardioCountsDownOnScreenBeforeRecordingAndNeverBeepsWithoutIt() throws {
        for name in ["Outdoor", "Record"] {
            let view = try phone("Cardio/\(name)CardioView.swift")
            #expect(view.contains("PreWorkoutCountdownView("), "\(name)")
            let session = try phone("Cardio/\(name)CardioView+Session.swift")
            #expect(session.contains("WorkoutCues.singleStart("), "\(name)")
            #expect(!session.contains("startBeepSequence"), "\(name)")
        }
        // Home must not add a second countdown in front of the recorder's own.
        let launch = try phone("Home/HomeView+Launch.swift")
        #expect(launch.contains("if case .outdoor = kind { launch(kind); return }"))
        #expect(launch.contains("if case .timer = kind { launch(kind); return }"))
        let countdown = try phone("Home/PreWorkoutCountdownView.swift")
        #expect(countdown.contains("(1...3).contains(remaining)"))
        #expect(!countdown.contains("confirmationDialog"))
    }
}
