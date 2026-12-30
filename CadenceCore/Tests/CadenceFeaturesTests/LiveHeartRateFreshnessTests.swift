import Foundation
import Testing
import CadenceCore
import CadenceFeatures
@testable import CadenceWorkoutFeatures

/// Owner, 2026-12-30: in cardio started on the Watch, the heart rate sometimes
/// kept showing the same old number for one to several minutes.
@Suite struct LiveHeartRateFreshnessTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func aReadingIsCurrentThenOldThenGone() {
        var hr = LiveHeartRateFreshness()
        #expect(hr.age(now: start) == .none)
        let new1 = hr.observe(bpm: 121, sampleEnd: start, now: start)
        #expect(new1)
        #expect(hr.age(now: at(14)) == .current)
        #expect(hr.age(now: at(15)) == .old)
        #expect(hr.age(now: at(29)) == .old)
        #expect(hr.age(now: at(30)) == .lost)
    }

    @Test func readingTheSameSampleEverySecondDoesNotKeepItCurrentOrCountItAgain() {
        var hr = LiveHeartRateFreshness()
        var counted = 0
        for second in 0..<180 where hr.observe(bpm: 121, sampleEnd: start, now: at(TimeInterval(second))) { counted += 1 }
        #expect(counted == 1)
        #expect(hr.age(now: at(180)) == .lost)
    }

    @Test func aNewReadingBringsTheNumberBack() {
        var hr = LiveHeartRateFreshness()
        _ = hr.observe(bpm: 121, sampleEnd: start, now: start)
        let new2 = hr.observe(bpm: 158, sampleEnd: at(118), now: at(120))
        #expect(new2)
        #expect(hr.age(now: at(120)) == .current)
    }

    @Test func aReadingThatArrivesLateHasItsRealAge() {
        var hr = LiveHeartRateFreshness()
        let new3 = hr.observe(bpm: 121, sampleEnd: start, now: at(40))
        #expect(new3)
        #expect(hr.age(now: at(40)) == .lost)
    }

    @Test func aWristValueWithoutATimeCountsOnlyWhenItChanges() {
        var hr = LiveHeartRateFreshness()
        let new4 = hr.observe(bpm: 121, sampleEnd: nil, now: start)
        #expect(new4)
        let new5 = hr.observe(bpm: 121, sampleEnd: nil, now: at(5))
        #expect(!new5)
        let new6 = hr.observe(bpm: 124, sampleEnd: nil, now: at(6))
        #expect(new6)
    }

    @Test func everyStrapReadingIsNewEvenWithTheSameValue() {
        var hr = LiveHeartRateFreshness()
        let new7 = hr.observe(bpm: 121, sampleEnd: nil, isStrap: true, now: start)
        #expect(new7)
        let new8 = hr.observe(bpm: 121, sampleEnd: nil, isStrap: true, now: at(1))
        #expect(new8)
        #expect(hr.age(now: at(15)) == .current)
    }

    @Test func zeroAndNonsenseAreNotReadings() {
        var hr = LiveHeartRateFreshness()
        let new9 = hr.observe(bpm: 0, sampleEnd: start, now: start)
        #expect(!new9)
        let new10 = hr.observe(bpm: .nan, sampleEnd: nil, isStrap: true, now: start)
        #expect(!new10)
        #expect(hr.age(now: at(60)) == .none)
    }

    @Test func theNextLookIsWhenTheAgeChanges() {
        var hr = LiveHeartRateFreshness()
        #expect(hr.secondsUntilAgeChanges(now: start) == nil)
        _ = hr.observe(bpm: 121, sampleEnd: start, now: start)
        #expect(hr.secondsUntilAgeChanges(now: at(5)) == 10)
        #expect(hr.secondsUntilAgeChanges(now: at(15)) == 15)
        #expect(hr.secondsUntilAgeChanges(now: at(30)) == nil)
    }

    @Test func aSilentStrapGivesWayToTheWristUntilItSpeaksAgain() {
        func wrist(silentFor seconds: TimeInterval) -> Bool {
            WatchStrapPolicy.usesWrist(source: .bluetooth, isStrapConnected: true,
                                       lastStrapReadingAt: start, now: at(seconds))
        }
        #expect(!wrist(silentFor: 1))
        #expect(!wrist(silentFor: 14))
        #expect(wrist(silentFor: 15))
        #expect(!WatchStrapPolicy.usesWrist(source: .bluetooth, isStrapConnected: true,
                                            lastStrapReadingAt: at(20), now: at(21)))
    }

    @Test func theZoneGoesWithTheNumber() {
        let metrics = CardioMetricsModel(kind: .run)
        metrics.updateHR(150)
        #expect(metrics.hrZone > 0)
        metrics.updateHR(nil)
        #expect(metrics.hrZone == 0)
    }

    // MARK: The shipped Watch code uses these rules

    @Test func everyRouteToTheWatchNumberGoesThroughTheRules() throws {
        for file in ["WatchWorkoutManager.swift", "WatchWorkoutManager+BLE.swift",
                     "WatchWorkoutManager+HeartRatePolling.swift", "WatchWorkoutManager+PhoneLaunch.swift"] {
            let source = try watch(file)
            #expect(!source.contains("currentBPM = bpm"), "\(file)")
            #expect(!source.contains("currentBPM = value"), "\(file)")
            #expect(!source.contains("currentBPM = reading"), "\(file)")
            #expect(!source.contains("currentBPM = newest"), "\(file)")
            #expect(!source.contains("accumulatedHR +="), "\(file)")
        }
        let live = try watch("WatchWorkoutManager+LiveHeartRate.swift")
        #expect(live.contains("liveHR.observe("))
        #expect(live.contains("currentBPM = nil"))
        #expect(try watch("WatchWorkoutManager.swift").contains("noteHeartRate(bpm, sampleEnd: sample.bpmSampleEnd)"))
        #expect(try watch("WatchWorkoutManager+BLE.swift").contains("noteHeartRate(value, sampleEnd: nil, isStrap: true)"))
        #expect(try watch("WatchWorkoutManager+HeartRatePolling.swift").contains("refreshHeartRateAge()"))
    }

    @Test func everyWatchHeartRateNumberTurnsGrayWhenOld() throws {
        for (file, count) in [("WatchCardioMetricFaces.swift", 2), ("WatchCardioDetailFaces.swift", 2),
                              ("WatchStrengthPages.swift", 1), ("WatchLiveViews.swift", 2),
                              ("WatchIntervalPhaseViews.swift", 2), ("WatchRestView.swift", 1),
                              ("WatchPhoneWorkoutView.swift", 1)] {
            let uses = try watch(file).components(separatedBy: ".grayWhenHeartRateIsOld()").count - 1
            #expect(uses == count, "\(file)")
        }
    }

    private func watch(_ file: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Cadence/Cadence Watch App Watch App/\(file)"),
                          encoding: .utf8)
    }
}
