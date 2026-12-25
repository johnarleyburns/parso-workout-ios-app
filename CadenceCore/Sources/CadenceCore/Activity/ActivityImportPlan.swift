import Foundation

/// The activities inside whatever the person picked: a Strava or Garmin export,
/// or single FIT, GPX and TCX files. Each is read only when its turn comes, so
/// ten years of runs never sit in memory together.
public struct ActivityImportPlan: Sendable {
    public enum Origin: String, Sendable { case strava, garmin, files }

    public enum Failure: Error, Equatable {
        case unknownFile
        case noActivities
    }

    public struct Item: Sendable, Equatable {
        public let name: String
        fileprivate let content: Content
        fileprivate let row: StravaRow?
    }

    fileprivate enum Content: Sendable, Equatable {
        case data(Data)
        case entry(archive: Int, ZipArchiveReader.Entry)
        /// Listed by Strava without a file, for example a hand-typed run.
        case rowOnly
    }

    /// One line of Strava's `activities.csv`.
    public struct StravaRow: Sendable, Equatable {
        var id: String
        var start: Date
        var name: String
        var sport: String
        var file: String?
        var elapsed: TimeInterval
        var moving: TimeInterval?
        var meters: Double?
        var climb: Double?
        var averageHR: Double?
        var maximumHR: Double?
        var calories: Double?
    }

    public let origin: Origin
    public let items: [Item]
    /// Weight sessions, yoga and other entries that are not runs, rides or swims.
    public let skippedOther: Int
    private let archives: [ZipArchiveReader]

    // MARK: Opening

    public init(data: Data, filename: String) throws {
        guard ZipArchiveReader.isZip(data) else {
            guard Self.isActivityFile(filename) || FITExport.isFIT(data) else { throw Failure.unknownFile }
            origin = .files
            items = [Item(name: filename, content: .data(data), row: nil)]
            skippedOther = 0
            archives = []
            return
        }
        var archives = [try ZipArchiveReader(data)]
        let root = archives[0]
        if let csv = root.entries.first(where: { Self.lastPart($0.path).lowercased() == "activities.csv" }) {
            let rows = try StravaCSV.rows(in: root.contents(of: csv))
            let prefix = String(csv.path.dropLast(Self.lastPart(csv.path).count))
            let entries = Dictionary(root.entries.map { ($0.path, $0) }, uniquingKeysWith: { a, _ in a })
            var items: [Item] = [], skipped = 0
            for row in rows {
                guard ActivitySportName.cardioType(row.sport) != nil else { skipped += 1; continue }
                if let file = row.file, let entry = entries[prefix + file] {
                    items.append(Item(name: row.name, content: .entry(archive: 0, entry), row: row))
                } else {
                    items.append(Item(name: row.name, content: .rowOnly, row: row))
                }
            }
            guard !items.isEmpty || skipped > 0 else { throw Failure.noActivities }
            origin = .strava
            self.items = items
            skippedOther = skipped
            self.archives = archives
            return
        }
        var items = Self.files(in: root, archive: 0)
        // Garmin's account export keeps the original files in zips inside the zip.
        for entry in root.entries where entry.path.lowercased().hasSuffix(".zip") {
            guard let inner = try? ZipArchiveReader(Self.onDisk(root.contents(of: entry))) else { continue }
            let found = Self.files(in: inner, archive: archives.count)
            guard !found.isEmpty else { continue }
            archives.append(inner)
            items += found
        }
        guard !items.isEmpty else { throw Failure.noActivities }
        origin = root.entries.contains { $0.path.contains("DI_CONNECT") } ? .garmin : .files
        self.items = items
        skippedOther = 0
        self.archives = archives
    }

    private static func files(in archive: ZipArchiveReader, archive index: Int) -> [Item] {
        archive.entries.filter { !$0.isDirectory && isActivityFile($0.path) && !$0.path.contains("__MACOSX") }
            .map { Item(name: lastPart($0.path), content: .entry(archive: index, $0), row: nil) }
    }

    /// Moves a large inner archive out of memory: the mapped file stays readable
    /// after it is deleted, and the system reads only the pages in use.
    private static func onDisk(_ data: Data) -> Data {
        guard data.count > 4_000_000 else { return data }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        guard (try? data.write(to: url)) != nil else { return data }
        return (try? Data(contentsOf: url, options: .alwaysMapped)) ?? data
    }

    static func isActivityFile(_ path: String) -> Bool {
        var name = path.lowercased()
        if name.hasSuffix(".gz") { name.removeLast(3) }
        return [".fit", ".gpx", ".tcx"].contains(where: name.hasSuffix)
    }

    private static func lastPart(_ path: String) -> String { path.split(separator: "/").last.map(String.init) ?? path }

    // MARK: Reading one item

    /// The activities in one item, ready to save. Monitoring and settings files,
    /// which Garmin exports next to activities, hold none.
    public func activities(in item: Item) throws -> [ExportCardio] {
        let data: Data
        switch item.content {
        case .rowOnly:
            return item.row.map { [$0.export(sourceName: "Strava")] } ?? []
        case .data(let value):
            data = value
        case .entry(let index, let entry):
            data = try archives[index].contents(of: entry)
        }
        var activities = try Self.parse(data)
        for i in activities.indices {
            if let row = item.row, activities.count == 1 { row.apply(to: &activities[i]) }
            Self.finish(&activities[i], sourceName: sourceName)
        }
        return activities.filter { ($0.end ?? $0.start).timeIntervalSince($0.start) >= 30 }
    }

    private var sourceName: String? {
        switch origin {
        case .strava: return "Strava"
        case .garmin: return "Garmin"
        case .files: return nil
        }
    }

    static func parse(_ raw: Data) throws -> [ExportCardio] {
        var data = raw
        if data.count >= 2, data[data.startIndex] == 0x1F, data[data.startIndex + 1] == 0x8B {
            #if canImport(Compression)
            data = try DataCompression.gunzip(data)
            #else
            throw ZipArchiveReader.Failure.unsupported
            #endif
        }
        return FITExport.isFIT(data) ? try FITExport.decode(data) : try ActivityXMLReader.read(trimmed(data))
    }

    /// Strava's TCX files start with spaces, which XML does not allow.
    private static func trimmed(_ data: Data) -> Data {
        guard let first = data.firstIndex(where: { ![0x20, 0x09, 0x0A, 0x0D].contains($0) }) else { return data }
        return Data(data[first...])
    }

    /// Works out what the file does not say, then keeps only the points needed
    /// to draw and measure it.
    static func finish(_ activity: inout ExportCardio, sourceName: String?) {
        var detail = CardioActivityDetail.decode(activity.activityDetailData)
        detail.importSource = sourceName ?? detail.importSource ?? "File"
        let route = (activity.routeSamples ?? []).map { LocationFix(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation) }
        if detail.pauses.isEmpty { detail.pauses = RouteThinning.stops(in: route) }
        if route.count > 1 {
            detail.bestEfforts = CardioRouteStore.bestEfforts(type: CardioType(rawValue: activity.type) ?? .other, route: route,
                                                              pauses: detail.pauses, distance: activity.distanceMeters)
            if activity.distanceMeters == nil {
                activity.distanceMeters = RouteAnalysis(route: route, pauses: detail.pauses).distanceMeters
            }
        }
        detail.cadence = RouteThinning.thin(detail.cadence)
        detail.power = RouteThinning.thin(detail.power)
        activity.activityDetailData = detail.json
        activity.isLogged = true
        activity.recordOriginRaw = CardioRecordOrigin.manuallyLogged.rawValue
        activity.importedWorkoutKindRaw = nil
        activity.hrSamples = activity.hrSamples.map { RouteThinning.thin($0) }
        activity.routeSamples = route.isEmpty ? nil : RouteThinning.thin(route).map {
            ExportRouteSample(t: $0.t, lat: $0.lat, lon: $0.lon, elevation: $0.elevation)
        }
    }
}

extension ActivityImportPlan.StravaRow {
    func apply(to activity: inout ExportCardio) {
        activity.id = ActivityIdentity.id(["strava", id])
        activity.customTitle = name.isEmpty ? nil : name
        activity.type = (ActivitySportName.cardioType(sport) ?? .other).rawValue
        activity.distanceMeters = meters ?? activity.distanceMeters
        activity.avgHeartRate = activity.avgHeartRate ?? averageHR
        activity.maxHeartRate = activity.maxHeartRate ?? maximumHR
        activity.activeEnergyKcal = calories ?? activity.activeEnergyKcal
        var detail = CardioActivityDetail.decode(activity.activityDetailData)
        detail.elevationGainMeters = climb ?? detail.elevationGainMeters
        if let moving, moving > 0, elapsed - moving > 1 { detail.statedMovingSeconds = moving }
        activity.activityDetailData = detail.json
    }

    func export(sourceName: String) -> ExportCardio {
        var activity = ExportCardio(id: ActivityIdentity.id(["strava", id]), type: "other", start: start,
                                    end: start.addingTimeInterval(elapsed), distanceMeters: nil, activeEnergyKcal: nil,
                                    avgHeartRate: nil, source: CardioSource.iphone.rawValue)
        apply(to: &activity)
        ActivityImportPlan.finish(&activity, sourceName: sourceName)
        return activity
    }
}

public enum RouteThinning {
    /// Gaps in a recording where the person did not move: the watch was paused.
    static func stops(in route: [LocationFix]) -> [CardioPause] {
        guard route.count > 1 else { return [] }
        return (1..<route.count).compactMap { i in
            let a = route[i - 1], b = route[i], gap = b.t - a.t
            guard gap >= 20 else { return nil }
            let meters = GeoMath.distance(lat1: a.lat, lon1: a.lon, lat2: b.lat, lon2: b.lon)
            return meters / gap < 0.5 ? CardioPause(start: a.t, end: b.t) : nil
        }
    }

    /// Keeps turns and a point at least every 10 seconds. A year of runs then
    /// takes a tenth of the space and still draws the same line.
    static func thin(_ route: [LocationFix]) -> [LocationFix] {
        guard route.count > 200 else { return route }
        var kept = [route[0]]
        var lastBearing: Double?
        for i in 1..<(route.count - 1) {
            let last = kept[kept.count - 1], fix = route[i]
            let meters = GeoMath.distance(lat1: last.lat, lon1: last.lon, lat2: fix.lat, lon2: fix.lon)
            let bearing = atan2((fix.lon - last.lon) * cos(fix.lat * .pi / 180), fix.lat - last.lat)
            var turn = abs(bearing - (lastBearing ?? bearing))
            if turn > .pi { turn = 2 * .pi - turn }
            // A long gap is a pause; both of its ends matter.
            let gapAfter = route[i + 1].t - fix.t >= 20, gapBefore = fix.t - route[i - 1].t >= 20
            guard fix.t - last.t >= 10 || (meters >= 8 && turn > 0.35) || gapAfter || gapBefore else { continue }
            kept.append(fix)
            lastBearing = bearing
        }
        kept.append(route[route.count - 1])
        return kept
    }

    static func thin(_ samples: [ExportHRSample], every seconds: TimeInterval = 10) -> [ExportHRSample] {
        guard samples.count > 200 else { return samples }
        var kept: [ExportHRSample] = []
        for sample in samples where sample.t - (kept.last?.t ?? -.infinity) >= seconds { kept.append(sample) }
        return kept
    }

    static func thin(_ samples: [CardioSensorPoint], every seconds: TimeInterval = 10) -> [CardioSensorPoint] {
        guard samples.count > 200 else { return samples }
        var kept: [CardioSensorPoint] = []
        for sample in samples where sample.t - (kept.last?.t ?? -.infinity) >= seconds { kept.append(sample) }
        return kept
    }
}
