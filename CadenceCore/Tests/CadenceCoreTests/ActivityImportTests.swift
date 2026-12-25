import Foundation
import Testing
@testable import CadenceCore

/// Phase 3: bringing a history over from Strava and Garmin.
struct ActivityImportTests {
    /// A zip whose entries are stored as they are.
    static func zip(_ files: [(String, Data)]) -> Data {
        var out = Data(), directory = Data()
        func le<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
        for (name, data) in files {
            let offset = UInt32(out.count), path = Data(name.utf8), size = UInt32(data.count)
            out += le(UInt32(0x0403_4B50)) + le(UInt16(20)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt32(0)) + le(UInt32(0))
            out += le(size) + le(size) + le(UInt16(path.count)) + le(UInt16(0)) + path + data
            directory += le(UInt32(0x0201_4B50)) + le(UInt16(20)) + le(UInt16(20)) + le(UInt16(0)) + le(UInt16(0))
            directory += le(UInt32(0)) + le(UInt32(0)) + le(size) + le(size) + le(UInt16(path.count))
            directory += le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt32(0)) + le(offset) + path
        }
        let start = UInt32(out.count)
        out += directory
        out += le(UInt32(0x0605_4B50)) + le(UInt16(0)) + le(UInt16(0)) + le(UInt16(files.count)) + le(UInt16(files.count))
        out += le(UInt32(directory.count)) + le(start) + le(UInt16(0))
        return out
    }

    static let gpx = """
    <?xml version="1.0" encoding="UTF-8"?>
    <gpx creator="Garmin Connect" version="1.1" xmlns="http://www.topografix.com/GPX/1/1"
      xmlns:ns3="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">
     <trk><name>Morning Run</name><type>running</type><trkseg>
      <trkpt lat="30.0000" lon="-97.0"><ele>150.0</ele><time>2025-12-24T12:00:00.000Z</time>
       <extensions><ns3:TrackPointExtension><ns3:hr>120</ns3:hr><ns3:cad>85</ns3:cad></ns3:TrackPointExtension></extensions></trkpt>
      <trkpt lat="30.0050" lon="-97.0"><ele>152.0</ele><time>2025-12-24T12:03:00Z</time>
       <extensions><ns3:TrackPointExtension><ns3:hr>150</ns3:hr><ns3:cad>88</ns3:cad></ns3:TrackPointExtension></extensions></trkpt>
      <trkpt lat="30.0051" lon="-97.0"><ele>152.0</ele><time>2025-12-24T12:08:00Z</time></trkpt>
      <trkpt lat="30.0100" lon="-97.0"><ele>160.0</ele><time>2025-12-24T12:11:00Z</time></trkpt>
     </trkseg></trk>
    </gpx>
    """

    static let tcx = """
      <?xml version="1.0"?>
    <TrainingCenterDatabase xmlns="http://www.garmin.com/xmlschemas/TrainingCenterDatabase/v2">
     <Activities><Activity Sport="Biking"><Id>2025-12-20T10:00:00Z</Id>
      <Lap StartTime="2025-12-20T10:00:00Z"><TotalTimeSeconds>600</TotalTimeSeconds><DistanceMeters>5000</DistanceMeters><Calories>100</Calories>
       <Track><Trackpoint><Time>2025-12-20T10:00:00Z</Time><Position><LatitudeDegrees>30</LatitudeDegrees><LongitudeDegrees>-97</LongitudeDegrees></Position>
        <AltitudeMeters>100</AltitudeMeters><DistanceMeters>0</DistanceMeters><HeartRateBpm><Value>110</Value></HeartRateBpm></Trackpoint></Track></Lap>
      <Lap StartTime="2025-12-20T10:10:00Z"><TotalTimeSeconds>600</TotalTimeSeconds><DistanceMeters>5200</DistanceMeters><Calories>110</Calories>
       <Track><Trackpoint><Time>2025-12-20T10:20:00Z</Time><DistanceMeters>10200</DistanceMeters><HeartRateBpm><Value>150</Value></HeartRateBpm>
        <Extensions><TPX xmlns="http://www.garmin.com/xmlschemas/ActivityExtension/v2"><Watts>210</Watts></TPX></Extensions></Trackpoint></Track></Lap>
     </Activity></Activities></TrainingCenterDatabase>
    """

    @Test func readsAGarminGPX() throws {
        let run = try #require(try ActivityXMLReader.read(Data(Self.gpx.utf8)).first)
        #expect(run.type == "run")
        #expect(run.customTitle == "Morning Run")
        #expect(run.end?.timeIntervalSince(run.start) == 660)
        #expect(run.hrSamples?.map(\.bpm) == [120, 150])
        #expect(abs((run.distanceMeters ?? 0) - 1_112) < 5)
        #expect(CardioActivityDetail.decode(run.activityDetailData).cadence.map(\.value) == [85, 88])
    }

    @Test func readsATCXWithLapsAndPower() throws {
        let plan = try ActivityImportPlan(data: Data(Self.tcx.utf8), filename: "ride.tcx")
        let ride = try #require(try plan.activities(in: plan.items[0]).first)
        let detail = CardioActivityDetail.decode(ride.activityDetailData)
        #expect(ride.type == "cycle")
        #expect(ride.distanceMeters == 10_200)
        #expect(ride.activeEnergyKcal == 210)
        #expect(detail.laps.map(\.distanceMeters) == [5_000, 5_200])
        #expect(detail.averagePower == 210)
        #expect(detail.importSource == "File")
    }

    @Test func aStopInTheFileIsAPause() throws {
        let plan = try ActivityImportPlan(data: Data(Self.gpx.utf8), filename: "run.gpx")
        let run = try #require(try plan.activities(in: plan.items[0]).first)
        let detail = CardioActivityDetail.decode(run.activityDetailData)
        #expect(detail.pauses == [CardioPause(start: 180, end: 480)])
        #expect(detail.movingSeconds(elapsed: 660) == 360)
        #expect(detail.bestEfforts?["1k"] != nil)
    }

    private static let csv = """
    Activity ID,Activity Date,Activity Name,Activity Type,Activity Description,Elapsed Time,Distance,Max Heart Rate,Filename,Elapsed Time,Moving Time,Distance,Elevation Gain,Average Heart Rate,Calories
    111,"Dec 24, 2025, 12:00:00 PM","Run, with \"\"friends\"\"",Run,,660,1.11,150,activities/111.gpx,660.0,400.0,1112.0,12.0,140.0,90.0
    222,"Dec 23, 2025, 7:30:00 AM",Pool,Swim,,1800,1.00,,,1800.0,1700.0,1000.0,,,
    333,"Dec 22, 2025, 7:30:00 AM",Lift,Weight Training,,1800,0,,,1800.0,1800.0,0,,,
    """

    @Test func aStravaArchiveBringsNamesTypesAndTypedInWorkouts() throws {
        let archive = Self.zip([("export/activities.csv", Data(Self.csv.utf8)),
                                ("export/activities/111.gpx", Data(Self.gpx.utf8)),
                                ("export/media/photo.jpg", Data([1, 2, 3]))])
        let plan = try ActivityImportPlan(data: archive, filename: "export_1.zip")
        #expect(plan.origin == .strava)
        #expect(plan.items.count == 2)
        #expect(plan.skippedOther == 1)
        let run = try #require(try plan.activities(in: plan.items[0]).first)
        #expect(run.customTitle == "Run, with \"friends\"")
        #expect(run.distanceMeters == 1_112)
        #expect(run.routeSamples?.count == 4)
        #expect(run.start == Date(timeIntervalSince1970: 1_766_577_600))
        #expect(CardioActivityDetail.decode(run.activityDetailData).importSource == "Strava")
        let swim = try #require(try plan.activities(in: plan.items[1]).first)
        #expect(swim.type == "swim")
        #expect(swim.distanceMeters == 1_000)
        #expect(CardioActivityDetail.decode(swim.activityDetailData).movingSeconds(elapsed: 1_800) == 1_700)
        #expect(swim.id == (try plan.activities(in: plan.items[1]).first?.id), "importing twice gives the same id")
    }

    @Test func aGarminExportIsReadThroughItsInnerZips() throws {
        let start = Date(timeIntervalSince1970: 1_766_577_600)
        let fit = try FITExport.encode([ExportCardio(id: UUID(), type: "run", start: start, end: start.addingTimeInterval(600),
                                                     distanceMeters: 2_000, activeEnergyKcal: nil, avgHeartRate: 140, source: "watch")])
        let inner = Self.zip([("a_1.fit", fit), ("a_2.fit", Data("not fit".utf8))])
        let archive = Self.zip([("DI_CONNECT/DI-Connect-Fitness-Uploaded-Files/UploadedFiles_0-_Part1.zip", inner),
                                ("DI_CONNECT/DI-Connect-User/user.json", Data("{}".utf8))])
        let plan = try ActivityImportPlan(data: archive, filename: "garmin.zip")
        #expect(plan.origin == .garmin)
        #expect(plan.items.count == 2)
        let run = try #require(try plan.activities(in: plan.items[0]).first)
        #expect(run.distanceMeters == 2_000)
        #expect(CardioActivityDetail.decode(run.activityDetailData).importSource == "Garmin")
        #expect(throws: (any Error).self) { try plan.activities(in: plan.items[1]) }
    }

    @Test func otherFilesAreRefusedPlainly() {
        #expect(throws: ActivityImportPlan.Failure.unknownFile) { try ActivityImportPlan(data: Data("hi".utf8), filename: "a.txt") }
        #expect(throws: ActivityImportPlan.Failure.noActivities) {
            try ActivityImportPlan(data: Self.zip([("a.txt", Data("hi".utf8))]), filename: "a.zip")
        }
        #expect(throws: ZipArchiveReader.Failure.self) { try ZipArchiveReader(Self.zip([("a", Data([1]))]).dropLast(30)) }
    }

    /// A FIT activity as a Garmin with a Connect IQ app writes it: developer
    /// fields in every record, and only the finer altitude.
    @Test func garminDeveloperFieldsDoNotBreakTheFile() throws {
        func le<T: FixedWidthInteger>(_ v: T) -> [UInt8] { withUnsafeBytes(of: v.littleEndian) { Array($0) } }
        var body: [UInt8] = []
        let t0: UInt32 = 1_100_000_000
        body += [0x40, 0, 0] + le(UInt16(18)) + [4, 253, 4, 0x86, 2, 4, 0x86, 5, 1, 0x00, 9, 4, 0x86]
        body += [0x61, 0, 0] + le(UInt16(20)) + [5, 253, 4, 0x86, 0, 4, 0x85, 1, 4, 0x85, 78, 4, 0x86, 3, 1, 0x02]
        body += [1, 0, 2, 0] // one developer field, two bytes
        let quarter = Int32(2_147_483_648 / 180 * 30)
        for i in 0..<3 as Range<UInt32> {
            body += [0x01] + le(t0 + i * 60) + le(quarter + Int32(i) * 30_000) + le(-quarter)
            body += le(UInt32((200 + 500) * 5)) + [140] + [0xAA, 0xBB]
        }
        body += [0x00] + le(t0 + 120) + le(t0) + [1] + le(UInt32(60_000))
        let header: [UInt8] = [12, 0x20, 0, 8] + le(UInt32(body.count)) + Array(".FIT".utf8)
        var crc: UInt16 = 0
        for byte in header + body {
            crc ^= UInt16(byte)
            for _ in 0..<8 { crc = crc & 1 != 0 ? (crc >> 1) ^ 0xA001 : crc >> 1 }
        }
        let run = try #require(try FITExport.decode(Data(header + body + le(crc))).first)
        #expect(run.type == "run")
        #expect(run.distanceMeters == 600)
        #expect(run.routeSamples?.count == 3)
        #expect(run.routeSamples?.allSatisfy { abs($0.elevation - 200) < 0.3 } == true)
        #expect(run.hrSamples?.map(\.bpm) == [140, 140, 140])
    }

    @Test func fitChecksumsFollowTheStandard() throws {
        #expect(FITExport.crc16(Array("123456789".utf8)) == 0xBB3D, "the published check value of CRC-16/ARC")
        let start = Date(timeIntervalSince1970: 1_766_577_600)
        let data = try FITExport.encode([ExportCardio(id: UUID(), type: "run", start: start, end: start.addingTimeInterval(600),
                                                      distanceMeters: 2_000, activeEnergyKcal: nil, avgHeartRate: nil, source: "iphone")])
        #expect(FITExport.crc16(Array(data)) == 0, "a file with its own checksum always sums to zero")
    }

    /// Exported by 1.1.1352: its own checksum, and no reserved byte in definitions.
    @Test func filesFromOlderVersionsStillOpen() throws {
        func le<T: FixedWidthInteger>(_ v: T) -> [UInt8] { withUnsafeBytes(of: v.littleEndian) { Array($0) } }
        let t0: UInt32 = 1_100_000_000
        var body: [UInt8] = [0x40, 0] + le(UInt16(18)) + [4, 253, 4, 0x86, 2, 4, 0x86, 5, 1, 0x00, 9, 4, 0x86]
        body += [0x00] + le(t0 + 600) + le(t0) + [2] + le(UInt32(900_000))
        var header: [UInt8] = [14, 0x20, 0x10, 0x08] + le(UInt32(body.count)) + Array(".FIT".utf8)
        header += le(FITExport.legacyCRC16(header))
        var file = header + body + le(FITExport.legacyCRC16(body))
        let ride = try #require(try FITExport.decode(Data(file)).first)
        #expect(ride.type == "cycle")
        #expect(ride.distanceMeters == 9_000)
        file[30] ^= 0xFF
        #expect(throws: FITExport.Error.invalidDataCRC) { try FITExport.decode(Data(file)) }
    }

    @Test func thinningKeepsTheShapeAndTheStops() {
        var route: [LocationFix] = []
        for i in 0..<2_000 {
            let lat = 30 + Double(min(i, 1_000)) * 0.00003, lon = -97 + Double(max(0, i - 1_000)) * 0.00003
            route.append(LocationFix(t: Double(i) + (i > 1_500 ? 120 : 0), lat: lat, lon: lon))
        }
        let thin = RouteThinning.thin(route)
        #expect(thin.count < 260)
        #expect(thin.first == route.first && thin.last == route.last)
        #expect(abs(GeoMath.pathDistance(thin) - GeoMath.pathDistance(route)) < GeoMath.pathDistance(route) * 0.01)
        #expect(RouteThinning.stops(in: thin) == [CardioPause(start: 1_500, end: 1_621)])
    }

    @Test func aWorkoutFromHealthAndItsFileAreTheSame() {
        let start = Date(timeIntervalSince1970: 1_000_000)
        func same(_ type: CardioType, _ offset: Double, _ length: Double) -> Bool {
            ActivityMatch.isSame(type: .run, start: start, end: start.addingTimeInterval(1_800), otherType: type,
                                 otherStart: start.addingTimeInterval(offset), otherEnd: start.addingTimeInterval(offset + length))
        }
        #expect(same(.run, 3, 1_790))
        #expect(same(.other, 0, 1_800))
        #expect(!same(.cycle, 0, 1_800))
        #expect(!same(.run, 1_900, 1_800))
    }

    @Test func theArchiveKeepsRouteAndHeartRate() throws {
        let route = RunnerRecordingTests.line(seconds: 100), hr = [HRSamplePoint(t: 4, bpm: 133)]
        let archive = ActivityTrackArchive(route: route, heartRate: hr)
        let back = try #require(ActivityTrackArchive.decode(archive.encoded()))
        #expect(back.route.count == 101)
        #expect(back.route[50].lat == route[50].lat)
        #expect(back.heartRate == hr)
        #expect(ActivityTrackArchive.decode(nil) == nil)
    }

    @Test func totalsCountEachWeekMonthAndSport() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        calendar.firstWeekday = 2
        func day(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 9))! }
        let shoe = GearItem(name: "Daily", kind: .shoes, startingMeters: 100_000)
        let entries = [DistanceEntry(type: .run, start: day(2026, 12, 21), meters: 5_000, movingSeconds: 1_500, gearID: shoe.id),
                       DistanceEntry(type: .run, start: day(2026, 12, 24), meters: 7_000, movingSeconds: 2_100),
                       DistanceEntry(type: .run, start: day(2026, 12, 20), meters: 9_000, movingSeconds: 2_700, gearID: shoe.id),
                       DistanceEntry(type: .cycle, start: day(2026, 12, 22), meters: 40_000, movingSeconds: 5_000)]
        let now = day(2026, 12, 24)
        #expect(DistanceTotals.current(entries, type: .run, period: .week, now: now, calendar: calendar)?.meters == 12_000)
        #expect(DistanceTotals.current(entries, type: .run, period: .month, now: now, calendar: calendar)?.count == 3)
        let weeks = DistanceTotals.series(entries, type: .run, period: .week, count: 3, now: now, calendar: calendar)
        #expect(weeks.map(\.meters) == [0, 9_000, 12_000])
        #expect(DistanceTotals.sports(in: entries) == [.run, .cycle])
        #expect(DistanceTotals.meters(on: shoe, in: entries) == 114_000)
        let a = UUID(), b = UUID()
        let best = BestEffortRecords.fastest([(a, now, ["5k": 1_500, "1k": 280]), (b, now, ["5k": 1_440])])
        #expect(best.map(\.workoutID) == [a, b])
        #expect(best.last?.seconds == 1_440)
    }
}
