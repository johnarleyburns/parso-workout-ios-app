import Foundation
import Testing
@testable import CadenceCore
@testable import CadenceWorkoutFeatures
import CadenceFeatures

/// Phase 2 of the runner plan: what the activity page shows and shares.
struct RunnerActivityPageTests {
    /// North at a speed given for each second.
    private func route(_ speeds: [Double], elevation: (Double) -> Double = { _ in 0 }) -> [LocationFix] {
        var meters = 0.0
        var fixes = [LocationFix(t: 0, lat: 30, lon: -97, elevation: elevation(0))]
        for (i, speed) in speeds.enumerated() {
            meters += speed
            fixes.append(LocationFix(t: Double(i + 1), lat: 30 + meters / 111_194.93, lon: -97, elevation: elevation(meters)))
        }
        return fixes
    }

    @Test func splitsAddUpAndNameTheRest() throws {
        let analysis = RouteAnalysis(route: route(Array(repeating: 4, count: 300) + Array(repeating: 2.5, count: 600)),
                                     heartRate: (0...900).map { HRSamplePoint(t: Double($0), bpm: $0 < 250 ? 130 : 160) })
        let splits = analysis.splits(every: 1_000)
        #expect(splits.count == 3)
        #expect(abs(splits[0].seconds - 250) < 1)
        #expect(abs((splits[0].averageHeartRate ?? 0) - 130) < 1)
        #expect(splits.map(\.isPartial) == [false, false, true])
        #expect(abs(splits.reduce(0) { $0 + $1.distanceMeters } - 2_700) < 1)
        #expect(abs(splits.reduce(0) { $0 + $1.seconds } - 900) < 1)
        #expect(ActivityPresentation.splitLabel(splits[2], unit: .kilometers) == "0.70")
        #expect(ActivityPresentation.barFraction(splits[0], fastest: ActivityPresentation.fastestPace(splits)) == 1)
    }

    @Test func aFewMetersPastTheMarkerAreNotASplit() {
        let analysis = RouteAnalysis(route: route(Array(repeating: 3, count: 335)))
        #expect(analysis.splits(every: 1_000).count == 1)
    }

    @Test func splitsAgreeWithTheDistanceOnScreen() {
        let analysis = RouteAnalysis(route: route(Array(repeating: 3, count: 1_000)), statedDistance: 3_100)
        #expect(analysis.distanceMeters == 3_100)
        #expect(analysis.splits(every: 1_000).count == 4)
        let wrong = RouteAnalysis(route: route(Array(repeating: 3, count: 1_000)), statedDistance: 9_000)
        #expect(abs(wrong.distanceMeters - 3_000) < 1, "a route that cannot match is not stretched")
    }

    @Test func theBestEffortIsTheFastestStretchAnywhere() throws {
        let speeds = Array(repeating: 2.5, count: 400) + Array(repeating: 5.0, count: 200) + Array(repeating: 2.5, count: 400)
        let analysis = RouteAnalysis(route: route(speeds))
        let best = try #require(analysis.bestEffort(meters: 1_000))
        #expect(abs(best - 200) < 1)
        #expect(analysis.bestEffort(meters: 5_000) == nil)
        #expect(Set(analysis.bestEfforts().keys) == ["1k", "mile"])
    }

    @Test func aBestEffortNeverIncludesAPause() throws {
        var fixes = route(Array(repeating: 4, count: 200))
        let resumed = route(Array(repeating: 4, count: 200)).map {
            LocationFix(t: $0.t + 500, lat: $0.lat + 800 / 111_194.93, lon: $0.lon)
        }
        fixes += resumed
        let analysis = RouteAnalysis(route: fixes, pauses: [CardioPause(start: 200, end: 500)])
        let best = try #require(analysis.bestEffort(meters: 1_000))
        #expect(abs(best - 250) < 3)
    }

    @Test func climbingIgnoresGPSNoise() {
        let flat = RouteAnalysis(route: route(Array(repeating: 3, count: 900), elevation: { 100 + sin($0) }))
        #expect(flat.elevationGainMeters < 3)
        let hill = RouteAnalysis(route: route(Array(repeating: 3, count: 900), elevation: { m in m < 1_350 ? m / 27 : 100 - m / 27 }))
        #expect(abs(hill.elevationGainMeters - 50) < 3)
        #expect(!RouteAnalysis(route: route([3, 3, 3])).hasElevation)
        #expect(hill.elevationChart().count > 10)
        #expect(abs((hill.paceChart().first?.value ?? 0) - 333) < 3)
    }

    @Test func sharingHidesHomeEvenOnALoop() {
        let out = route(Array(repeating: 3, count: 500))
        let back = out.reversed().enumerated().map { LocationFix(t: 501 + Double($0.offset), lat: $0.element.lat, lon: $0.element.lon) }
        let trimmed = RouteAnalysis.trimmed(out + back, hiding: 200)
        #expect(!trimmed.isEmpty)
        #expect(trimmed.allSatisfy { GeoMath.distance(lat1: $0.lat, lon1: $0.lon, lat2: 30, lon2: -97) > 200 })
        #expect(RouteAnalysis.trimmed(route(Array(repeating: 3, count: 30)), hiding: 200).isEmpty)
        #expect(RouteAnalysis.trimmed(out, hiding: 0).count == out.count)
    }

    private func activity() -> ExportCardio {
        let start = Date(timeIntervalSince1970: 1_766_600_000)
        var detail = CardioActivityDetail()
        detail.pauses = [CardioPause(start: 300, end: 360)]
        detail.laps = [CardioLap(start: 0, end: 200, activeSeconds: 200, distanceMeters: 600),
                       CardioLap(start: 200, end: 660, activeSeconds: 400, distanceMeters: 1_200)]
        detail.cadence = [CardioSensorPoint(t: 10, value: 88)]
        detail.power = [CardioSensorPoint(t: 10, value: 210)]
        var fixes = route(Array(repeating: 3, count: 300), elevation: { 150 + $0 / 100 })
        fixes += fixes.dropFirst().map { LocationFix(t: $0.t + 360, lat: $0.lat + 900 / 111_194.93, lon: $0.lon, elevation: $0.elevation) }
        return ExportCardio(id: UUID(), type: "cycle", start: start, end: start.addingTimeInterval(660),
                            distanceMeters: 1_800, activeEnergyKcal: 100, avgHeartRate: 140, source: "iphone",
                            customTitle: "Hill <loop> & back", activityDetailData: detail.json,
                            hrSamples: [.init(t: 5, bpm: 120), .init(t: 100, bpm: 150)],
                            routeSamples: fixes.map { .init(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) })
    }

    @Test func gpxIsValidAndSplitsAtPauses() throws {
        let text = String(decoding: try ActivityFileWriter.data(for: activity(), format: .gpx), as: UTF8.self)
        #expect(text.hasPrefix("<?xml"))
        #expect(text.components(separatedBy: "<trkseg>").count == 3)
        #expect(text.contains("Hill &lt;loop&gt; &amp; back"))
        #expect(text.contains("<gpxtpx:hr>150</gpxtpx:hr>"))
        #expect(text.contains("<type>cycling</type>"))
        #expect(ActivityFileWriter.filename(type: .run, start: Date(timeIntervalSince1970: 0), format: .fit,
                                            calendar: { var c = Calendar(identifier: .gregorian); c.timeZone = .gmt; return c }())
            == "Cladiron-Run-1970-01-01.fit")
    }

    @Test func fitKeepsMovingTimeSensorsAndTheRealDistance() throws {
        let data = try ActivityFileWriter.data(for: activity(), format: .fit)
        let back = try #require(try FITExport.decode(data).first)
        let detail = CardioActivityDetail.decode(back.activityDetailData)
        #expect(back.type == "cycle")
        #expect(detail.laps == CardioActivityDetail.decode(activity().activityDetailData).laps)
        #expect(detail.statedMovingSeconds == 600)
        #expect(detail.power.contains(CardioSensorPoint(t: 10, value: 210)))
        #expect(detail.cadence.contains(CardioSensorPoint(t: 10, value: 88)))
        #expect(back.routeSamples?.count == activity().routeSamples?.count)
    }

    @Test func hidingTheRouteLeavesTheFigures() throws {
        let data = try ActivityFileWriter.data(for: activity(), format: .fit, hiding: 200)
        let back = try #require(try FITExport.decode(data).first)
        #expect(back.distanceMeters == 1_800)
        let route = try #require(back.routeSamples)
        #expect(route.allSatisfy { GeoMath.distance(lat1: $0.lat, lon1: $0.lon, lat2: 30, lon2: -97) > 199 })
        #expect(!ActivityFileWriter.supports(.gpx, hasRoute: false))
    }

    @Test func eachSportReadsItsOwnWay() {
        var figures = ActivityFigures(type: .run, distanceMeters: 5_000, movingSeconds: 1_500, elapsedSeconds: 1_502,
                                      climbMeters: 30, averageHR: 150)
        var kinds = ActivityPresentation.metrics(figures, unit: .miles).map(\.kind)
        #expect(kinds == [.distance, .movingTime, .rate, .climb, .averageHR])
        figures.elapsedSeconds = 1_700
        kinds = ActivityPresentation.metrics(figures, unit: .miles).map(\.kind)
        #expect(kinds.contains(.elapsedTime))
        func rate(_ f: ActivityFigures) -> String? {
            ActivityPresentation.metrics(f, unit: .kilometers).first { $0.kind == .rate }?.value
        }
        #expect(rate(figures) == "5:00 /km")
        figures.type = .cycle
        #expect(rate(figures) == "12.0 km/h")
        let swim = ActivityFigures(type: .swim, distanceMeters: 1_000, movingSeconds: 1_200, elapsedSeconds: 1_200, poolLengthMeters: 25)
        #expect(rate(swim) == "2:00 /100 m")
        #expect(ActivityPresentation.metrics(swim, unit: .miles).first?.value == "1000 m", "a meter pool is read in meters")
    }
}
