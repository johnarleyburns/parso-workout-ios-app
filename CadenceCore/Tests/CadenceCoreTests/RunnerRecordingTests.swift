import Foundation
import Testing
@testable import CadenceCore

/// Phase 1 of the runner plan: distance, pauses, units and recovery.
struct RunnerRecordingTests {
    /// Points heading north at `speed` meters per second, one a second.
    static func line(from t0: Double = 0, seconds: Int, speed: Double = 3, startMeters: Double = 0,
                     accuracy: Double = 5, elevation: (Double) -> Double = { _ in 100 }) -> [LocationFix] {
        (0...seconds).map { s in
            let meters = startMeters + Double(s) * speed
            return LocationFix(t: t0 + Double(s), lat: 30 + meters / 111_194.93, lon: -97,
                               elevation: elevation(meters), horizontalAccuracy: accuracy)
        }
    }

    @Test func aSteadyRunMeasuresItsDistance() {
        var track = RouteTrackBuilder(type: .run)
        for fix in Self.line(seconds: 600) { track.add(fix, speed: 3) }
        #expect(abs(track.distanceMeters - 1_800) < 5)
        let pace = track.currentPace(at: 600)
        #expect(abs((pace ?? 0) - 333) < 6)
    }

    @Test func weakStaleAndImpossiblePointsAreIgnored() {
        var track = RouteTrackBuilder(type: .run)
        let good = Self.line(seconds: 60)
        let kept1 = track.add(LocationFix(t: -20, lat: 31, lon: -97, horizontalAccuracy: 5))
        #expect(!kept1, "cached before the start")
        for fix in good { track.add(fix) }
        let before = track.distanceMeters
        let kept2 = track.add(LocationFix(t: 61, lat: 30.01, lon: -97, horizontalAccuracy: 5))
        #expect(!kept2, "a jump")
        let kept3 = track.add(LocationFix(t: 62, lat: good[60].lat, lon: -96.9999, horizontalAccuracy: 80))
        #expect(!kept3, "uncertain")
        let kept4 = track.add(LocationFix(t: 63, lat: good[60].lat, lon: -96.9999, horizontalAccuracy: -1))
        #expect(!kept4, "invalid")
        #expect(track.distanceMeters == before)
    }

    @Test func standingStillAddsNothing() {
        var track = RouteTrackBuilder(type: .run)
        track.add(LocationFix(t: 0, lat: 30, lon: -97, horizontalAccuracy: 8), speed: 0)
        for s in 1...300 {
            let drift = sin(Double(s)) * 0.00004
            track.add(LocationFix(t: Double(s), lat: 30 + drift, lon: -97 - drift, horizontalAccuracy: 8), speed: 0.1)
        }
        #expect(track.distanceMeters == 0)
    }

    @Test func movingWhilePausedNeverCounts() {
        var track = RouteTrackBuilder(type: .run)
        for fix in Self.line(seconds: 100) { track.add(fix) }
        track.pause(at: 100)
        for fix in Self.line(from: 101, seconds: 98, startMeters: 300) { track.add(fix) }
        track.resume(at: 200)
        for fix in Self.line(from: 200, seconds: 100, startMeters: 600) { track.add(fix) }
        #expect(abs(track.distanceMeters - 600) < 4)
        #expect(track.pauses == [CardioPause(start: 100, end: 200)])
        let analysis = RouteAnalysis(route: track.fixes, pauses: track.pauses)
        #expect(abs(analysis.distanceMeters - 600) < 4)
        let moving = analysis.splits(every: 10_000).first?.seconds ?? 0
        #expect(abs(moving - 200) < 3)
    }

    @Test func anAutomaticPauseGivesBackTheDriftAfterMovementStopped() {
        var track = RouteTrackBuilder(type: .run)
        for fix in Self.line(seconds: 120) { track.add(fix) }
        track.pause(at: 60)
        #expect(abs(track.distanceMeters - 180) < 4)
    }

    @Test func movingTimeLeavesPausesOut() {
        var detail = CardioActivityDetail()
        #expect(detail.json.isEmpty)
        #expect(detail.movingSeconds(elapsed: 500) == 500)
        detail.pauses = [CardioPause(start: 100, end: 160), CardioPause(start: 480, end: 600)]
        #expect(detail.movingSeconds(elapsed: 500) == 420)
        #expect(CardioActivityDetail.decode(detail.json) == detail)
        #expect(CardioActivityDetail.decode("not json").isEmpty)
        let merged = CardioPauses.normalized([.init(start: 50, end: 80), .init(start: 10, end: 60), .init(start: 90, end: 400)],
                                             duration: 100)
        #expect(merged == [.init(start: 10, end: 80), .init(start: 90, end: 100)])
    }

    @Test func distancesAndPacesFollowTheUnit() {
        #expect(DistanceFormat.distance(1_609.344, unit: .miles) == "1.00 mi")
        #expect(DistanceFormat.distance(5_000, unit: .kilometers) == "5.00 km")
        #expect(DistanceFormat.distance(400, unit: .kilometers) == "400 m")
        #expect(DistanceFormat.pace(secPerKm: 300, unit: .kilometers) == "5:00 /km")
        #expect(DistanceFormat.pace(secPerKm: 300, unit: .miles) == "8:02 /mi")
        #expect(DistanceFormat.rate(secPerKm: 120, type: .cycle, unit: .kilometers) == "30.0 km/h")
        #expect(DistanceFormat.rate(secPerKm: 1_200, type: .swim, unit: .kilometers) == "2:00 /100 m")
        #expect(DistanceFormat.rate(secPerKm: 1_200, type: .swim, unit: .kilometers, poolLengthMeters: 22.86) == "1:50 /100 yd")
        #expect(DistanceFormat.pace(secPerKm: nil, unit: .miles) == "—")
    }

    @Test func eachMileIsAnnouncedOnceWithItsOwnTime() {
        var cues = SplitCueTracker(unit: .miles)
        var found: [SplitCue] = []
        for s in 0...1_300 {
            if let cue = cues.update(distanceMeters: Double(s) * 3, movingSeconds: Double(s)) { found.append(cue) }
        }
        #expect(found.map(\.index) == [1, 2])
        #expect(found.allSatisfy { abs($0.seconds - 536.4) < 1 })
        var resumed = SplitCueTracker(unit: .kilometers)
        resumed.catchUp(distanceMeters: 2_500, movingSeconds: 800)
        let early = resumed.update(distanceMeters: 2_900, movingSeconds: 920)
        let third = resumed.update(distanceMeters: 3_010, movingSeconds: 960)
        #expect(early == nil)
        #expect(third?.index == 3)
    }

    @Test func aRunSurvivesACrash() throws {
        let store = CardioJournalStore(directory: FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString))
        defer { store.clear() }
        #expect(store.load() == nil)
        var track = RouteTrackBuilder(type: .run)
        for fix in Self.line(seconds: 300) { track.add(fix) }
        track.pause(at: 300)
        let start = Date(timeIntervalSince1970: 1_000_000)
        let entry = CardioJournalEntry(sessionID: UUID(), type: .run, start: start,
                                       savedAt: start.addingTimeInterval(400), track: track,
                                       hrSamples: [.init(t: 5, bpm: 140)], laps: [], customTitle: nil, goalMeters: 5_000)
        try store.save(entry)
        let loaded = try #require(store.load())
        #expect(loaded == entry)
        #expect(loaded.isWorthRecovering)
        #expect(loaded.summary.id == entry.sessionID)
        #expect(abs((loaded.summary.distanceMeters ?? 0) - 900) < 4)
        #expect(loaded.summary.movingSeconds == 300)
        store.clear()
        #expect(store.load() == nil)
    }

    @Test func theWatchRouteFileKeepsEveryPoint() throws {
        let route = Self.line(seconds: 14_400, speed: 2.9)
        let file = WatchRouteFile(workoutID: UUID(), route: route)
        let data = try file.encoded()
        let back = try WatchRouteFile.decode(data)
        #expect(back.workoutID == file.workoutID)
        #expect(back.route.count == route.count)
        #expect(back.route.last?.lat == route.last?.lat)
    }

    @Test func heartRateInAPauseIsLeftOutOfZones() {
        var detail = CardioActivityDetail()
        detail.pauses = [CardioPause(start: 10, end: 20)]
        let start = Date(timeIntervalSince1970: 0)
        let summary = CardioWorkoutSummary(id: UUID(), type: .run, start: start, end: start.addingTimeInterval(40),
                                           hrSamples: [.init(t: 5, bpm: 120), .init(t: 15, bpm: 90), .init(t: 30, bpm: 150)],
                                           detail: detail)
        #expect(summary.movingSeconds == 30)
        #expect(summary.movingHRSamples == [.init(t: 5, bpm: 120), .init(t: 20, bpm: 150)])
    }

    @Test func aWatchCompletionWithoutTheNewFieldsStillDecodes() throws {
        let start = Date(timeIntervalSince1970: 0)
        let old = WatchCardioCompletion(type: .run, start: start, end: start.addingTimeInterval(60), gpsEnabled: true)
        var object = try #require(JSONSerialization.jsonObject(with: old.encoded()) as? [String: Any])
        object["detail"] = nil
        object["hasRoute"] = nil
        let decoded = try WatchCardioCompletion.decode(JSONSerialization.data(withJSONObject: object))
        #expect(decoded.detail == nil)
        #expect(decoded.movingSeconds == 60)
    }
}
