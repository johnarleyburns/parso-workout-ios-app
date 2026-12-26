import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// Reads the activities in a GPX or TCX file.
public enum ActivityXMLReader {
    public enum Failure: Error, Equatable { case unreadable, noTimes }

    struct Point {
        var time: Date?
        var lat: Double?
        var lon: Double?
        var elevation: Double?
        var bpm: Double?
        var cadence: Double?
        var power: Double?
        var meters: Double?
    }

    struct Activity {
        var name: String?
        var sport: String?
        var points: [Point] = []
        var laps: [(start: Date, seconds: TimeInterval, meters: Double)] = []
        var calories: Double = 0
    }

    public static func read(_ data: Data) throws -> [ExportCardio] {
        let handler = Handler()
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.delegate = handler
        guard parser.parse() else { throw Failure.unreadable }
        let result = handler.activities.compactMap(export)
        guard !result.isEmpty else { throw Failure.noTimes }
        return result
    }

    private static func export(_ activity: Activity) -> ExportCardio? {
        let points = activity.points.filter { $0.time != nil }.sorted { ($0.time ?? .distantPast) < ($1.time ?? .distantPast) }
        guard let start = points.first?.time ?? activity.laps.first?.start else { return nil }
        let lapEnd = activity.laps.last.map { $0.start.addingTimeInterval($0.seconds) }
        guard let end = [points.last?.time, lapEnd].compactMap({ $0 }).max(), end > start else { return nil }
        func offset(_ point: Point) -> TimeInterval { (point.time ?? start).timeIntervalSince(start) }
        let route = points.compactMap { p -> ExportRouteSample? in
            guard let lat = p.lat, let lon = p.lon, !(lat == 0 && lon == 0) else { return nil }
            return ExportRouteSample(t: offset(p), lat: lat, lon: lon, elevation: p.elevation ?? 0)
        }
        let heartRate = points.compactMap { p in p.bpm.flatMap { $0 > 0 ? ExportHRSample(t: offset(p), bpm: $0) : nil } }
        func sensor(_ value: (Point) -> Double?) -> [CardioSensorPoint] {
            let all = points.compactMap { p in value(p).map { CardioSensorPoint(t: offset(p), value: $0) } }
            return all.contains { $0.value > 0 } ? all : []
        }
        var detail = CardioActivityDetail()
        detail.cadence = sensor(\.cadence)
        detail.power = sensor(\.power)
        detail.averageCadence = average(detail.cadence)
        detail.averagePower = average(detail.power)
        if activity.laps.count > 1 {
            detail.laps = activity.laps.map {
                let from = max(0, $0.start.timeIntervalSince(start))
                return CardioLap(start: from, end: from + $0.seconds, activeSeconds: $0.seconds, distanceMeters: $0.meters)
            }
        }
        let lapMeters = activity.laps.reduce(0) { $0 + $1.meters }
        let measured = lapMeters > 0 ? lapMeters : points.compactMap(\.meters).max() ?? 0
        let routeMeters = GeoMath.pathDistance(route.map { LocationFix(t: $0.t, lat: $0.lat, lon: $0.lon) })
        let distance = measured > 0 ? measured : routeMeters
        let type = ActivitySportName.cardioType(activity.sport) ?? .other
        let bpms = heartRate.map(\.bpm)
        return ExportCardio(
            id: ActivityIdentity.id(["xml", String(Int(start.timeIntervalSince1970)), String(Int(end.timeIntervalSince1970)),
                                     type.rawValue]),
            type: type.rawValue, start: start, end: end, distanceMeters: distance > 0 ? distance : nil,
            activeEnergyKcal: activity.calories > 0 ? activity.calories : nil,
            avgHeartRate: bpms.isEmpty ? nil : bpms.reduce(0, +) / Double(bpms.count),
            source: CardioSource.iphone.rawValue, maxHeartRate: bpms.max(), isLogged: true,
            customTitle: activity.name, activityDetailData: detail.isEmpty ? nil : detail.json,
            hrSamples: heartRate.isEmpty ? nil : heartRate, routeSamples: route.isEmpty ? nil : route)
    }

    private static func average(_ points: [CardioSensorPoint]) -> Double? {
        points.isEmpty ? nil : points.reduce(0) { $0 + $1.value } / Double(points.count)
    }

    private final class Handler: NSObject, XMLParserDelegate {
        var activities: [Activity] = []
        private var path: [String] = []
        private var text = ""
        private var point: Point?
        private var lap: (start: Date, seconds: TimeInterval, meters: Double)?
        private let plain = ISO8601DateFormatter()
        private let fractional: ISO8601DateFormatter = {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return f
        }()

        private func date(_ text: String?) -> Date? {
            guard let text else { return nil }
            return plain.date(from: text) ?? fractional.date(from: text)
        }

        private func edit(_ change: (inout Activity) -> Void) {
            if !activities.isEmpty { change(&activities[activities.count - 1]) }
        }

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String]) {
            path.append(name)
            text = ""
            switch name {
            case "trk":
                activities.append(Activity())
            case "Activity":
                activities.append(Activity(sport: attributes["Sport"]))
            case "trkpt":
                point = Point(lat: attributes["lat"].flatMap(Double.init), lon: attributes["lon"].flatMap(Double.init))
            case "Trackpoint":
                point = Point()
            case "Lap":
                lap = date(attributes["StartTime"]).map { ($0, 0, 0) }
            default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            path.removeLast()
            let parent = path.last
            let number = Double(value)
            text = ""
            switch name {
            case "trkpt", "Trackpoint":
                if let point { edit { $0.points.append(point) } }
                point = nil
            case "Lap":
                if let lap, lap.seconds > 0 { edit { $0.laps.append(lap) } }
                lap = nil
            case "name" where parent == "trk": edit { $0.name = value.isEmpty ? nil : value }
            case "type" where parent == "trk": edit { $0.sport = value }
            case "TotalTimeSeconds": lap?.seconds = number ?? 0
            case "DistanceMeters":
                if point != nil { point?.meters = number } else { lap?.meters = number ?? 0 }
            case "Calories": if let number { edit { $0.calories += number } }
            case "time", "Time": if point != nil { point?.time = date(value) }
            case "ele", "AltitudeMeters": point?.elevation = number
            case "LatitudeDegrees": point?.lat = number
            case "LongitudeDegrees": point?.lon = number
            case "hr": point?.bpm = number
            case "Value" where parent == "HeartRateBpm": point?.bpm = number
            case "cad", "Cadence", "RunCadence": point?.cadence = number
            case "power", "Watts", "PowerInWatts": point?.power = number
            default: break
            }
        }
    }
}

/// The names other apps use for sports.
public enum ActivitySportName {
    /// nil for names that are not cardio, such as weight training.
    public static func cardioType(_ name: String?) -> CardioType? {
        guard let name else { return nil }
        let key = name.lowercased().filter { $0.isLetter || $0.isNumber }
        switch key {
        case "9": return .run  // Strava's own GPX numbers
        case "1": return .cycle
        case "10", "4": return .walk
        default: break
        }
        if notCardio.contains(where: key.contains) { return nil }
        if key.contains("run") || key.contains("jog") || key.contains("treadmill") { return .run }
        if key.contains("ride") || key.contains("cycl") || key.contains("bik") { return .cycle }
        if key.contains("swim") { return .swim }
        if key.contains("walk") || key.contains("hik") || key.contains("snowshoe") { return .walk }
        if key.contains("row") { return .rowing }
        if key.contains("elliptical") { return .elliptical }
        if key.contains("stair") { return .stairClimber }
        if key.contains("hiit") || key.contains("highintensity") { return .hiit }
        if key.contains("boxing") { return .boxing }
        if key.contains("danc") { return .dance }
        return .other
    }

    private static let notCardio = ["weight", "strength", "yoga", "pilates", "crossfit", "golf", "meditation"]
}

/// The same activity always gets the same id, so importing twice adds nothing.
public enum ActivityIdentity {
    public static func id(_ parts: [String]) -> UUID {
        let seed = (["cladiron-activity-v1"] + parts).joined(separator: "|")
        var first: UInt64 = 14_695_981_039_346_656_037
        var second: UInt64 = 10_995_116_282_114_630_141
        for byte in seed.utf8 {
            first = (first ^ UInt64(byte)) &* 1_099_511_628_211
            second = (second ^ (UInt64(byte) &+ 0x9D)) &* 1_405_861_558_103
        }
        var b = [UInt8](repeating: 0, count: 16)
        for i in 0..<8 {
            b[i] = UInt8(truncatingIfNeeded: first >> UInt64(i * 8))
            b[i + 8] = UInt8(truncatingIfNeeded: second >> UInt64(i * 8))
        }
        b[6] = (b[6] & 0x0F) | 0x50
        b[8] = (b[8] & 0x3F) | 0x80
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7],
                           b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
}
