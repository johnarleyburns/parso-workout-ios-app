import Foundation
import Testing
import CadenceCore
import CadenceFeatures
@testable import CadenceWorkoutFeatures

struct MultisportTests {
    private let gun = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func aTriathlonRunsThroughItsLegsAndTimesTheGaps() {
        var race = MultisportRace(kind: .triathlon)
        #expect(race.currentType == .swim && race.nextType == .cycle && !race.isInTransition)
        race.beginLeg(at: gun)
        race.finishLeg(at: gun + 900, meters: 750)
        #expect(race.isInTransition && race.currentType == .cycle)
        race.beginLeg(at: gun + 1_020)
        #expect(race.reference.legIndex == 1)
        race.finishLeg(at: gun + 3_420, meters: 20_000)
        race.beginLeg(at: gun + 3_480)
        race.finishLeg(at: gun + 4_980, meters: 5_000)
        #expect(race.isFinished)
        let transitions = race.result.rows.compactMap { row -> TimeInterval? in
            if case .transition(_, let seconds) = row { return seconds } else { return nil }
        }
        #expect(transitions == [120, 60])
        #expect(race.result.totalSeconds == 4_980)
    }

    @Test func endingEarlyKeepsTheLegsAlreadyDone() {
        var race = MultisportRace(kind: .duathlon)
        race.beginLeg(at: gun)
        race.finishLeg(at: gun + 600, meters: 2_000)
        race.end()
        #expect(race.isFinished && race.legs.count == 1 && race.currentType == nil)
    }

    @Test func aRaceSurvivesARestart() throws {
        var race = MultisportRace(kind: .brick, poolLengthMeters: nil)
        race.beginLeg(at: gun)
        let copy = try JSONDecoder().decode(MultisportRace.self, from: JSONEncoder().encode(race))
        #expect(copy == race)
    }

    @Test func thePhoneRebuildsTheResultFromTheSavedLegs() {
        let id = UUID()
        let legs: [CardioWorkout] = [(.run, 4_000.0, 1), (.cycle, 0.0, 0)].map { type, offset, index in
            let row = CardioWorkout(type: type, start: gun + offset, end: gun + offset + 1_000, distance: 5_000)
            row.activityDetail.multisport = MultisportLegReference(raceID: id, race: .brick, legIndex: index)
            return row
        }
        let result = MultisportResult(workouts: legs + [CardioWorkout(type: .run, start: gun)], raceID: id)
        #expect(result?.legs.map(\.type) == [.cycle, .run])
        #expect(result?.totalSeconds == 5_000)
    }

    @Test func swimSpecKeepsAYardPool() {
        let race = MultisportRace(kind: .triathlon, poolLengthMeters: WatchSwimSetup.yardPool)
        #expect(race.spec(for: .swim).poolLengthMeters == WatchSwimSetup.yardPool)
        #expect(MultisportRace(kind: .triathlon).spec(for: .swim).location == .openWater)
        #expect(WatchSwimSetup.configuration(mode: .lapPool, poolLength: 22.86).poolLengthMeters == WatchSwimSetup.yardPool)
        #expect(WatchSwimSetup.configuration(mode: .lapPool, poolLength: 31).poolLengthMeters == 25)
    }

    @Test func yardLengthsCountWhole() {
        var progress = WatchSwimProgress(poolLengthMeters: WatchSwimSetup.yardPool)
        for lengths in 1...80 {
            progress.update(distanceMeters: (0..<lengths).reduce(0) { sum, _ in sum + WatchSwimSetup.yardPool })
            #expect(progress.lapCount == lengths)
        }
    }

    @Test func swimmersSeePacePerHundredInTheirPoolsUnit() {
        let metrics = CardioMetricsModel(kind: .swim, distanceUnit: .miles, poolLengthMeters: 25)
        metrics.updateElapsed(120)
        metrics.updateDistance(100)
        #expect(metrics.formatPace() == "2:00 /100 m")
        #expect(metrics.formatDistance() == "100 m")
        let yards = CardioMetricsModel(kind: .swim, distanceUnit: .miles, poolLengthMeters: WatchSwimSetup.yardPool)
        yards.updateElapsed(90)
        yards.updateDistance(91.44)
        #expect(yards.formatPace() == "1:30 /100 yd")
        #expect(yards.formatDistance() == "100 yd")
    }

    // MARK: Bike sensors

    @Test func cadenceComesFromCrankTurnsAcrossAWraparound() {
        var decoder = BikeSensorDecoder()
        func message(_ turns: UInt16, _ time: UInt16) -> Data {
            Data([2, UInt8(turns & 0xFF), UInt8(turns >> 8), UInt8(time & 0xFF), UInt8(time >> 8)])
        }
        #expect(decoder.speedAndCadence(message(65_535, 65_024), now: gun).cadence == nil)
        // One turn and one more past zero, in 1,365 ticks: about 90 a minute.
        let rpm = decoder.speedAndCadence(message(1, 853), now: gun + 1.3).cadence
        #expect(abs((rpm ?? 0) - 90) < 0.2)
        #expect(decoder.speedAndCadence(message(1, 853), now: gun + 2).cadence == nil)
        #expect(decoder.speedAndCadence(message(1, 853), now: gun + 6).cadence == 0)
    }

    @Test func powerSkipsOptionalFieldsBeforeTheCrank() {
        var decoder = BikeSensorDecoder()
        // Balance, torque, wheel and crank fields all present.
        func message(_ turns: UInt8, _ time: UInt16) -> Data {
            Data([0x35, 0, 210, 0, 50, 1, 2, 0, 0, 0, 0, 0, 0, turns, 0, UInt8(time & 0xFF), UInt8(time >> 8)])
        }
        #expect(decoder.power(message(1, 0), now: gun).power == 210)
        #expect(decoder.power(message(2, 1_024), now: gun + 1).cadence == 60)
        #expect(decoder.power(Data([0, 0]), now: gun).power == nil)
    }

    @Test func aSixHourRideStaysSmallAndKeepsItsAverage() {
        var series = SensorSeries()
        for t in 0..<21_600 { series.add(85, at: Double(t)) }
        #expect(series.points.count <= 401)
        #expect((series.points.last?.t ?? 0) > 21_000)
        #expect(series.average == 85)
    }

    /// Why long workouts are sent as files.
    @Test func aThreeHourRideIsTooBigForAMessage() throws {
        let samples = (0..<2_160).map { HRSamplePoint(t: Double($0) * 5.03, bpm: 141.5) }
        let ride = WatchCardioCompletion(type: .cycle, start: gun, end: gun + 10_800, hrSamples: samples)
        let data = try ride.encoded()
        #expect(data.count > WatchCardioCompletion.largestMessage)
        #expect(try WatchCardioCompletion.decode(data).hrSamples.count == 2_160)
    }

    @Test func averagesLeaveOutCoasting() {
        var series = SensorSeries()
        for (t, value) in [(0.0, 80.0), (1, 100), (6, 0), (12, 90)] { series.add(value, at: t) }
        #expect(series.average == 90)
        #expect(series.points.map(\.t) == [0, 6, 12])
    }
}
