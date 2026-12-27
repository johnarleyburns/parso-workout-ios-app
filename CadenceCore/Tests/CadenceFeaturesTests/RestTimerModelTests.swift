import Foundation
import Testing
import CadenceFeatures
import CadenceWorkoutFeatures

/// Moved from Cadence/CadenceTests/CadenceTests.swift (test-pyramid Phase 2).
struct RestTimerModelTests {
    private let start = Date(timeIntervalSince1970: 1_000)
    private func after(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    @Test func startSetsRemainingAndRuns() {
        let m = RestTimerModel()
        m.start(seconds: 90)
        #expect(m.remaining == 90)
        #expect(m.total == 90)
        #expect(m.isRunning)
    }

    @Test func tickDecrementsAndStopsAtZero() {
        let m = RestTimerModel()
        m.start(seconds: 2, now: start)
        m.tick(now: after(1)); #expect(m.remaining == 1); #expect(m.isRunning)
        m.tick(now: after(2)); #expect(m.remaining == 0); #expect(!m.isRunning)
        m.tick(now: after(3)); #expect(m.remaining == 0)
    }

    @Test func skipStopsImmediately() {
        let m = RestTimerModel()
        m.start(seconds: 90)
        m.skip()
        #expect(m.remaining == 0)
        #expect(!m.isRunning)
    }

    @Test func add30ExtendsRunningTimer() {
        let m = RestTimerModel()
        m.start(seconds: 10)
        m.add(30)
        #expect(m.remaining == 40)
    }

    @Test func progressReflectsElapsed() {
        let m = RestTimerModel()
        m.start(seconds: 10, now: start)
        m.tick(now: after(1)); m.tick(now: after(2))
        #expect(abs(m.progress - 0.2) <= 1e-9)
    }

    @Test func zeroDurationDoesNotRun() {
        let m = RestTimerModel()
        m.start(seconds: 0)
        #expect(!m.isRunning)
        #expect(m.progress == 0)
    }

    @Test func pauseFreezesTheCountdownAndResumeContinuesIt() {
        let m = RestTimerModel()
        m.start(seconds: 90, now: start)
        m.pause(now: start)
        #expect(m.isPaused)
        m.tick(now: after(1)); m.tick(now: after(20))
        #expect(m.remaining == 90)
        m.add(60, now: after(20))
        #expect(m.remaining == 150)
        m.resume(now: after(20))
        #expect(!m.isPaused)
        m.tick(now: after(21))
        #expect(m.remaining == 149)
    }

    /// iOS sends no ticks to an app in the background. The rest runs on anyway.
    @Test func restKeepsRunningInTheBackground() {
        let m = RestTimerModel()
        m.start(seconds: 90, now: start)
        m.tick(now: after(1))
        m.tick(now: after(41.2))
        #expect(m.remaining == 49)
        m.add(30, now: after(41.2))
        m.tick(now: after(42))
        #expect(m.remaining == 78)
        m.tick(now: after(500))
        #expect(m.isOver && !m.isRunning && m.endsAt == nil)
    }

    @Test func ticksALittleEarlyOrLateNeitherRepeatNorSkip() {
        let m = RestTimerModel()
        m.start(seconds: 5, now: start)
        var shown: [Int] = []
        for moment in [0.98, 2.03, 2.99, 4.01, 4.97] { m.tick(now: after(moment)); shown.append(m.remaining) }
        #expect(shown == [4, 3, 2, 1, 0])
    }

    @Test func startingOrSkippingClearsAPause() {
        let m = RestTimerModel()
        m.start(seconds: 30)
        m.pause()
        m.start(seconds: 10)
        #expect(!m.isPaused)
        #expect(m.remaining == 10)
        m.pause()
        m.skip()
        #expect(!m.isPaused)
    }
}
