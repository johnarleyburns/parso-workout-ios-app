import Foundation

/// One activity as a file other apps read. Strava, Garmin Connect and most
/// training sites take both formats.
public enum ActivityFileWriter {
    public enum Format: String, CaseIterable, Sendable, Identifiable {
        case fit, gpx
        public var id: String { rawValue }
        public var fileExtension: String { rawValue }
    }

    /// `hiding` removes the route near its start and end. Distance, time and
    /// heart rate stay: they do not say where someone lives.
    public static func data(for activity: ExportCardio, format: Format, hiding meters: Double = 0) throws -> Data {
        var activity = activity
        if meters > 0, let route = activity.routeSamples, !route.isEmpty {
            let fixes = route.map { LocationFix(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) }
            activity.routeSamples = RouteAnalysis.trimmed(fixes, hiding: meters)
                .map { ExportRouteSample(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) }
        }
        switch format {
        case .fit: return try FITExport.encode([activity])
        case .gpx: return Data(gpx(activity).utf8)
        }
    }

    /// GPX holds places, so an activity without a route has nothing to put in it.
    public static func supports(_ format: Format, hasRoute: Bool) -> Bool { format == .fit || hasRoute }

    static func gpx(_ activity: ExportCardio) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        let type = CardioType(rawValue: activity.type) ?? .other
        let name = escaped(activity.customTitle ?? type.displayName)
        let heartRate = (activity.hrSamples ?? []).sorted { $0.t < $1.t }
        let pauses = CardioActivityDetail.decode(activity.activityDetailData).pauses
        var next = 0
        var bpm: Double?
        var segments: [[String]] = [[]]
        var previous: TimeInterval?
        for fix in (activity.routeSamples ?? []).sorted(by: { $0.t < $1.t }) {
            while next < heartRate.count, heartRate[next].t <= fix.t {
                bpm = heartRate[next].bpm
                next += 1
            }
            // A pause ends one track segment; a line across it was never run.
            if let previous, pauses.contains(where: { $0.start >= previous - 1 && $0.end <= fix.t + 1 }) {
                segments.append([])
            }
            previous = fix.t
            var point = "<trkpt lat=\"\(coordinate(fix.lat))\" lon=\"\(coordinate(fix.lon))\">"
            point += "<ele>\(String(format: "%.1f", fix.elevation))</ele>"
            point += "<time>\(iso.string(from: activity.start.addingTimeInterval(fix.t)))</time>"
            if let bpm {
                point += "<extensions><gpxtpx:TrackPointExtension><gpxtpx:hr>\(Int(bpm.rounded()))</gpxtpx:hr>"
                    + "</gpxtpx:TrackPointExtension></extensions>"
            }
            segments[segments.count - 1].append(point + "</trkpt>")
        }
        let body = segments.filter { !$0.isEmpty }
            .map { "<trkseg>\n" + $0.joined(separator: "\n") + "\n</trkseg>" }.joined(separator: "\n")
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Cladiron" xmlns="http://www.topografix.com/GPX/1/1" \
        xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1">
        <metadata><time>\(iso.string(from: activity.start))</time></metadata>
        <trk><name>\(name)</name><type>\(gpxType(type))</type>
        \(body)
        </trk>
        </gpx>

        """
    }

    private static func coordinate(_ value: Double) -> String { String(format: "%.7f", value) }

    private static func gpxType(_ type: CardioType) -> String {
        switch type {
        case .run: return "running"
        case .walk: return "walking"
        case .cycle: return "cycling"
        case .swim: return "swimming"
        case .rowing: return "rowing"
        default: return "other"
        }
    }

    static func escaped(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// "Cladiron-Run-2026-12-24.fit": nothing in it needs escaping anywhere.
    public static func filename(type: CardioType, start: Date, format: Format, calendar: Calendar = .current) -> String {
        let day = calendar.dateComponents([.year, .month, .day], from: start)
        let date = String(format: "%04d-%02d-%02d", day.year ?? 0, day.month ?? 0, day.day ?? 0)
        let sport = type.rawValue.prefix(1).uppercased() + type.rawValue.dropFirst()
        return "Cladiron-\(sport)-\(date).\(format.fileExtension)"
    }
}
