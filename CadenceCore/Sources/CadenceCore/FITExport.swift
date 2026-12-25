import Foundation

/// Minimal, standards-compatible FIT activity codec.
///
/// FIT is an interchange format for recorded activities, not a general
/// application backup. This codec preserves cardio sessions, duration,
/// distance, calories, heart-rate summaries, heart-rate samples, and route
/// samples. Strength sets, assessments, preferences, and Coach state remain
/// JSON-only because FIT has no portable representation for them.
public enum FITExport {
    public enum Error: Swift.Error, Equatable, LocalizedError {
        case invalidHeader
        case invalidHeaderCRC
        case invalidDataCRC
        case truncated
        case unsupportedDefinition
        case noActivities
        case dateOutOfRange

        public var errorDescription: String? {
            switch self {
            case .invalidHeader: "That file is not a valid FIT activity file."
            case .invalidHeaderCRC: "The FIT file header is corrupted."
            case .invalidDataCRC: "The FIT file data is corrupted."
            case .truncated: "The FIT file ended before all of its data was available."
            case .unsupportedDefinition: "This FIT file uses an unsupported message definition."
            case .noActivities: "The FIT file contains no recorded activities."
            case .dateOutOfRange: "A workout date cannot be represented by FIT."
            }
        }
    }

    private static let fitEpoch = Date(timeIntervalSince1970: 631_065_600)
    private static let fitSignature = Array(".FIT".utf8)

    public static func isFIT(_ data: Data) -> Bool {
        guard data.count >= 12 else { return false }
        return Array(data[8..<12]) == fitSignature
    }

    public static func encode(_ cardio: [ExportCardio]) throws -> Data {
        var body: [UInt8] = []
        let definitions = Definitions()
        var localDefinitions: Set<Int> = []

        func emit(_ message: Message, local: Int) {
            let definition = definitions.definition(for: message.global)
            if !localDefinitions.contains(local) {
                appendDefinition(definition, local: local, to: &body)
                localDefinitions.insert(local)
            }
            body.append(UInt8(local))
            for field in definition.fields {
                body.append(contentsOf: message.values[field.number] ?? invalidBytes(for: field))
            }
        }

        let firstDate = cardio.map(\.start).min() ?? Date()
        emit(fileIDMessage(createdAt: firstDate), local: 0)

        for workout in cardio {
            let start = workout.start
            let end = workout.end ?? start
            let endDate = max(start, end)
            let startTimestamp = try timestamp(start)
            let endTimestamp = try timestamp(endDate)
            let elapsed = max(0, endDate.timeIntervalSince(start))
            let detail = CardioActivityDetail.decode(workout.activityDetailData)
            let samples = RecordSamples(workout: workout, detail: detail)
            let records = recordTimes(for: workout, detail: detail, duration: elapsed)
            let moving = detail.movingSeconds(elapsed: elapsed)

            emit(sessionMessage(for: workout, startTimestamp: startTimestamp,
                                endTimestamp: endTimestamp, elapsed: elapsed, moving: moving,
                                lapCount: UInt16(clamping: max(1, detail.laps.count))), local: 1)
            for time in records {
                emit(recordMessage(samples, time: time, duration: elapsed,
                                   startTimestamp: startTimestamp), local: 2)
            }
            if detail.laps.isEmpty {
                emit(lapMessage(for: workout, endTimestamp: endTimestamp, elapsed: elapsed, moving: moving), local: 3)
            } else {
                for lap in detail.laps { emit(lapMessage(lap, startTimestamp: startTimestamp), local: 3) }
            }
            emit(activityMessage(endTimestamp: endTimestamp, elapsed: elapsed), local: 4)
        }

        var output: [UInt8] = []
        var headerWithoutCRC: [UInt8] = [
            14,             // header size
            0x20,           // FIT protocol 2.0
            0x10, 0x08      // profile version 2.16
        ]
        headerWithoutCRC.append(contentsOf: u32(UInt32(body.count)))
        headerWithoutCRC.append(contentsOf: fitSignature)
        output.append(contentsOf: headerWithoutCRC)
        output.append(contentsOf: u16(crc16(headerWithoutCRC)))
        output.append(contentsOf: body)
        output.append(contentsOf: u16(crc16(output)))
        return Data(output)
    }

    public static func decode(_ data: Data) throws -> [ExportCardio] {
        let bytes = Array(data)
        guard bytes.count >= 14, isFIT(data) else { throw Error.invalidHeader }
        let headerSize = Int(bytes[0])
        guard headerSize >= 12, headerSize <= bytes.count else { throw Error.invalidHeader }
        let bodySize = Int(readUInt32(bytes, at: 4, littleEndian: true))
        let bodyStart = headerSize
        let bodyEnd = bodyStart + bodySize
        guard bodyEnd + 2 <= bytes.count else { throw Error.truncated }
        if headerSize >= 14 {
            let expected = readUInt16(bytes, at: headerSize - 2, littleEndian: true)
            let header = Array(bytes[0..<(headerSize - 2)])
            // Zero means the writer left the header checksum out, which is allowed.
            guard expected == 0 || expected == crc16(header) || expected == legacyCRC16(header) else {
                throw Error.invalidHeaderCRC
            }
        }
        let expectedDataCRC = readUInt16(bytes, at: bodyEnd, littleEndian: true)
        // The checksum covers the header too. A 14-byte header ends in its own
        // checksum and so adds nothing; the older 12-byte one does.
        let isStandard = expectedDataCRC == crc16(Array(bytes[0..<bodyEnd]))
        // Older Cladiron files also left a reserved byte out of each definition.
        guard isStandard || expectedDataCRC == legacyCRC16(Array(bytes[bodyStart..<bodyEnd])) else {
            throw Error.invalidDataCRC
        }

        var definitions: [Int: Definition] = [:]
        var sessions: [SessionDraft] = []
        var records: [RecordDraft] = []
        var cursor = bodyStart
        var lastTimestamp: UInt32?
        var developerBytes: [Int: Int] = [:]
        var laps: [LapDraft] = []

        while cursor < bodyEnd {
            let header = bytes[cursor]
            cursor += 1
            if header & 0x80 == 0, header & 0x40 != 0 {
                let local = Int(header & 0x0F)
                if isStandard { cursor += 1 }
                guard cursor + 5 <= bodyEnd else { throw Error.truncated }
                let architecture = bytes[cursor]
                cursor += 1
                let global = readUInt16(bytes, at: cursor, littleEndian: architecture == 0)
                cursor += 2
                let fieldCount = Int(bytes[cursor])
                cursor += 1
                guard cursor + fieldCount * 3 <= bodyEnd else { throw Error.truncated }
                var fields: [Field] = []
                for _ in 0..<fieldCount {
                    fields.append(Field(number: bytes[cursor], size: Int(bytes[cursor + 1]),
                                        baseType: bytes[cursor + 2], architecture: architecture))
                    cursor += 3
                }
                // Developer fields (added by Garmin Connect IQ apps) are skipped, but
                // their bytes are in every message and must be counted.
                if header & 0x20 != 0 {
                    guard cursor < bodyEnd else { throw Error.truncated }
                    let developerCount = Int(bytes[cursor])
                    cursor += 1
                    guard cursor + developerCount * 3 <= bodyEnd else { throw Error.truncated }
                    var size = 0
                    for _ in 0..<developerCount {
                        size += Int(bytes[cursor + 1])
                        cursor += 3
                    }
                    developerBytes[local] = size
                } else {
                    developerBytes[local] = nil
                }
                definitions[local] = Definition(global: global, fields: fields)
                continue
            }

            let compressed = header & 0x80 != 0
            let local = compressed ? Int((header >> 5) & 0x03) : Int(header & 0x0F)
            guard let definition = definitions[local] else { throw Error.unsupportedDefinition }
            var values: [UInt8: Scalar] = [:]
            var compressedTimestamp: UInt32?
            if compressed {
                guard let lastTimestamp else { throw Error.unsupportedDefinition }
                let offset = UInt32(header & 0x1F)
                let base = lastTimestamp & ~UInt32(0x1F)
                var candidate = base | offset
                if candidate <= lastTimestamp { candidate += 0x20 }
                compressedTimestamp = candidate
            }
            for field in definition.fields {
                if compressed && field.number == 253 {
                    continue
                }
                guard cursor + field.size <= bodyEnd else { throw Error.truncated }
                let fieldBytes = Array(bytes[cursor..<(cursor + field.size)])
                cursor += field.size
                if let scalar = decodeScalar(fieldBytes, baseType: field.baseType,
                                             architecture: field.architecture) {
                    values[field.number] = scalar
                }
            }
            cursor += developerBytes[local] ?? 0
            guard cursor <= bodyEnd else { throw Error.truncated }
            if let compressedTimestamp {
                values[253] = .unsigned(UInt64(compressedTimestamp))
            }
            if let timestamp = values[253]?.unsignedValue {
                lastTimestamp = UInt32(clamping: timestamp)
            }
            switch definition.global {
            case 18:
                sessions.append(SessionDraft(values: values))
            case 19:
                laps.append(LapDraft(values: values))
            case 20:
                records.append(RecordDraft(values: values))
            default:
                break
            }
        }

        if sessions.isEmpty, !records.isEmpty {
            let timestamps = records.compactMap { $0.timestamp }
            guard let first = timestamps.min() else { throw Error.noActivities }
            let last = timestamps.max() ?? first
            sessions = [SessionDraft(start: first, end: last)]
        }
        guard !sessions.isEmpty else { throw Error.noActivities }

        let decoded = sessions.enumerated().compactMap { index, session -> ExportCardio? in
            guard let startTimestamp = session.startTimestamp else { return nil }
            let start = date(for: startTimestamp)
            let fallbackEnd = start.addingTimeInterval(session.elapsedSeconds ?? 0)
            let end = session.endTimestamp.map(date(for:)) ?? fallbackEnd
            let endTimestamp = session.endTimestamp ?? (try? timestamp(end))
            let matchingRecords = records.filter { record in
                guard let timestamp = record.timestamp else { return false }
                guard let endTimestamp else { return timestamp >= startTimestamp }
                return timestamp >= startTimestamp && timestamp <= endTimestamp + 1
            }
            let hrSamples = matchingRecords.compactMap { record -> ExportHRSample? in
                guard let bpm = record.heartRate, let timestamp = record.timestamp else { return nil }
                return ExportHRSample(t: max(0, Double(timestamp - startTimestamp)), bpm: bpm)
            }
            let routeSamples = matchingRecords.compactMap { record -> ExportRouteSample? in
                guard let lat = record.latitude, let lon = record.longitude,
                      let timestamp = record.timestamp else { return nil }
                return ExportRouteSample(t: max(0, Double(timestamp - startTimestamp)),
                                         lat: lat, lon: lon, elevation: record.elevation ?? 0)
            }
            let averageHR = session.averageHeartRate ?? average(hrSamples.map(\.bpm))
            let maximumHR = session.maximumHeartRate ?? hrSamples.map(\.bpm).max()
            let id = stableImportedID(index: index, start: startTimestamp,
                                      end: endTimestamp ?? startTimestamp,
                                      sport: session.sport,
                                      distance: session.distanceMeters,
                                      calories: session.calories)
            let elapsed = max(0, end.timeIntervalSince(start))
            let detail = activityDetail(session: session, laps: laps, records: matchingRecords,
                                        startTimestamp: startTimestamp, elapsed: elapsed)
            return ExportCardio(id: id, type: cardioType(for: session.sport), start: start,
                                end: end, distanceMeters: session.distanceMeters,
                                activeEnergyKcal: session.calories,
                                avgHeartRate: averageHR, source: CardioSource.iphone.rawValue,
                                maxHeartRate: maximumHR, isLogged: true,
                                importedWorkoutKindRaw: importedKind(for: session.sport),
                                activityDetailData: detail.isEmpty ? nil : detail.json,
                                hrSamples: hrSamples.isEmpty ? nil : hrSamples,
                                routeSamples: routeSamples.isEmpty ? nil : routeSamples)
        }
        guard !decoded.isEmpty else { throw Error.noActivities }
        return decoded
    }

    // MARK: FIT message construction

    private struct Field {
        let number: UInt8
        let size: Int
        let baseType: UInt8
        let architecture: UInt8
    }

    private struct Definition {
        let global: UInt16
        let fields: [Field]
    }

    private struct Message {
        let global: UInt16
        let values: [UInt8: [UInt8]]
    }

    private struct Definitions {
        private let all: [UInt16: Definition] = [
            0: Definition(global: 0, fields: [
                Field(number: 0, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 1, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 2, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 3, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 4, size: 4, baseType: 0x86, architecture: 0)
            ]),
            18: Definition(global: 18, fields: [
                Field(number: 253, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 0, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 1, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 2, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 3, size: 4, baseType: 0x85, architecture: 0),
                Field(number: 4, size: 4, baseType: 0x85, architecture: 0),
                Field(number: 5, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 6, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 7, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 8, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 9, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 11, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 16, size: 1, baseType: 0x02, architecture: 0),
                Field(number: 17, size: 1, baseType: 0x02, architecture: 0),
                Field(number: 25, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 26, size: 2, baseType: 0x84, architecture: 0)
            ]),
            19: Definition(global: 19, fields: [
                Field(number: 253, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 0, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 1, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 2, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 7, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 8, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 9, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 11, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 15, size: 1, baseType: 0x02, architecture: 0),
                Field(number: 16, size: 1, baseType: 0x02, architecture: 0)
            ]),
            20: Definition(global: 20, fields: [
                Field(number: 253, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 0, size: 4, baseType: 0x85, architecture: 0),
                Field(number: 1, size: 4, baseType: 0x85, architecture: 0),
                Field(number: 2, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 3, size: 1, baseType: 0x02, architecture: 0),
                Field(number: 4, size: 1, baseType: 0x02, architecture: 0),
                Field(number: 7, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 5, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 6, size: 2, baseType: 0x84, architecture: 0)
            ]),
            34: Definition(global: 34, fields: [
                Field(number: 253, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 0, size: 4, baseType: 0x86, architecture: 0),
                Field(number: 1, size: 2, baseType: 0x84, architecture: 0),
                Field(number: 2, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 3, size: 1, baseType: 0x00, architecture: 0),
                Field(number: 4, size: 1, baseType: 0x00, architecture: 0)
            ])
        ]

        func definition(for global: UInt16) -> Definition { all[global]! }
    }

    private static func appendDefinition(_ definition: Definition, local: Int, to body: inout [UInt8]) {
        body.append(0x40 | UInt8(local))
        body.append(0) // reserved
        body.append(0) // little-endian architecture
        body.append(contentsOf: u16(definition.global))
        body.append(UInt8(definition.fields.count))
        for field in definition.fields {
            body.append(field.number)
            body.append(UInt8(field.size))
            body.append(field.baseType)
        }
    }

    private static func fileIDMessage(createdAt: Date) -> Message {
        Message(global: 0, values: [0: [4], 1: u16(255), 2: u16(0), 3: u32(0),
                                     4: (try? timestamp(createdAt)).map(u32) ?? u32(0)])
    }

    private static func sessionMessage(for workout: ExportCardio, startTimestamp: UInt32,
                                       endTimestamp: UInt32, elapsed: TimeInterval,
                                       moving: TimeInterval, lapCount: UInt16) -> Message {
        let route = workout.routeSamples?.min { $0.t < $1.t }
        var values: [UInt8: [UInt8]] = [
            253: u32(endTimestamp), 0: [8], 1: [1], 2: u32(startTimestamp),
            5: [sport(for: workout.type)], 6: [0],
            7: u32(milliseconds(elapsed)), 8: u32(milliseconds(moving)),
            9: u32(scaledUInt32(workout.distanceMeters, scale: 100)),
            11: u16(scaledUInt16(workout.activeEnergyKcal, scale: 1)),
            16: u8(workout.avgHeartRate), 17: u8(workout.maxHeartRate),
            25: u16(0), 26: u16(lapCount)
        ]
        if let route {
            values[3] = sint32(semicircles(route.lat))
            values[4] = sint32(semicircles(route.lon))
        }
        return Message(global: 18, values: values)
    }

    /// Readings by time, so a four-hour ride does not search every list again for
    /// each of its thousands of records.
    private struct RecordSamples {
        private var heartRate: [Int: Double] = [:]
        private var cadence: [Int: Double] = [:]
        private var power: [Int: Double] = [:]
        private var route: [Int: (fix: ExportRouteSample, meters: Double)] = [:]
        private let hasRoute: Bool
        private let distance: Double?

        init(workout: ExportCardio, detail: CardioActivityDetail) {
            func key(_ t: TimeInterval) -> Int { Int((t * 100).rounded()) }
            for sample in workout.hrSamples ?? [] { heartRate[key(sample.t)] = sample.bpm }
            for sample in detail.cadence { cadence[key(sample.t)] = sample.value }
            for sample in detail.power { power[key(sample.t)] = sample.value }
            let fixes = (workout.routeSamples ?? []).sorted { $0.t < $1.t }
            var meters: [Double] = [], total = 0.0
            for i in fixes.indices {
                if i > 0 {
                    total += GeoMath.distance(lat1: fixes[i - 1].lat, lon1: fixes[i - 1].lon,
                                              lat2: fixes[i].lat, lon2: fixes[i].lon)
                }
                meters.append(total)
            }
            let stated = workout.distanceMeters ?? total
            let scale = total > 0 ? stated / total : 1
            for i in fixes.indices { route[key(fixes[i].t)] = (fixes[i], meters[i] * scale) }
            hasRoute = total > 0
            distance = workout.distanceMeters
        }

        struct Record {
            var bpm, cadence, power, meters: Double?
            var fix: ExportRouteSample?
        }

        func record(at time: TimeInterval, duration: TimeInterval) -> Record {
            let key = Int((time * 100).rounded())
            let point = route[key]
            var meters = point?.meters
            // Indoors there is no route, so the distance is spread evenly.
            if meters == nil, !hasRoute, let distance, duration > 0 {
                meters = distance * min(1, max(0, time / duration))
            }
            return Record(bpm: heartRate[key], cadence: cadence[key], power: power[key], meters: meters, fix: point?.fix)
        }
    }

    private static func recordMessage(_ samples: RecordSamples, time: TimeInterval,
                                      duration: TimeInterval, startTimestamp: UInt32) -> Message {
        let record = samples.record(at: time, duration: duration)
        var values: [UInt8: [UInt8]] = [253: u32(startTimestamp + UInt32(max(0, time.rounded())))]
        if let fix = record.fix {
            values[0] = sint32(semicircles(fix.lat))
            values[1] = sint32(semicircles(fix.lon))
            values[2] = u16(scaledUInt16(fix.elevation + 500, scale: 5))
        }
        if let bpm = record.bpm { values[3] = u8(bpm) }
        if let cadence = record.cadence { values[4] = u8(cadence) }
        if let power = record.power { values[7] = u16(scaledUInt16(power, scale: 1)) }
        if let meters = record.meters { values[5] = u32(scaledUInt32(meters, scale: 100)) }
        return Message(global: 20, values: values)
    }

    private static func lapMessage(for workout: ExportCardio, endTimestamp: UInt32,
                                   elapsed: TimeInterval, moving: TimeInterval) -> Message {
        Message(global: 19, values: [253: u32(endTimestamp), 0: [9], 1: [1],
                                      2: u32(endTimestamp - UInt32(max(0, elapsed.rounded()))),
                                      7: u32(milliseconds(elapsed)), 8: u32(milliseconds(moving)),
                                      9: u32(scaledUInt32(workout.distanceMeters, scale: 100)),
                                      11: u16(scaledUInt16(workout.activeEnergyKcal, scale: 1)),
                                      15: u8(workout.avgHeartRate), 16: u8(workout.maxHeartRate)])
    }

    private static func lapMessage(_ lap: CardioLap, startTimestamp: UInt32) -> Message {
        let start = startTimestamp + UInt32(max(0, lap.start.rounded()))
        return Message(global: 19, values: [
            253: u32(startTimestamp + UInt32(max(0, lap.end.rounded()))), 0: [9], 1: [1], 2: u32(start),
            7: u32(milliseconds(lap.end - lap.start)), 8: u32(milliseconds(lap.activeSeconds)),
            9: u32(scaledUInt32(lap.distanceMeters, scale: 100))])
    }

    private static func activityMessage(endTimestamp: UInt32, elapsed: TimeInterval) -> Message {
        Message(global: 34, values: [253: u32(endTimestamp), 0: u32(milliseconds(elapsed)),
                                      1: u16(1), 2: [0], 3: [26], 4: [1]])
    }

    private static func recordTimes(for workout: ExportCardio, detail: CardioActivityDetail, duration: TimeInterval) -> [TimeInterval] {
        var times = Set<Double>()
        workout.hrSamples?.forEach { times.insert(max(0, min(duration, $0.t))) }
        workout.routeSamples?.forEach { times.insert(max(0, min(duration, $0.t))) }
        detail.cadence.forEach { times.insert(max(0, min(duration, $0.t))) }
        detail.power.forEach { times.insert(max(0, min(duration, $0.t))) }
        if times.isEmpty { times.insert(0) }
        return times.sorted()
    }

    // MARK: Decoder support

    private struct SessionDraft {
        let values: [UInt8: Scalar]
        init(values: [UInt8: Scalar]) { self.values = values }
        init(start: UInt32, end: UInt32) {
            values = [2: .unsigned(UInt64(start)), 253: .unsigned(UInt64(end)),
                      7: .unsigned(UInt64(end - start))]
        }
        var startTimestamp: UInt32? { values[2]?.unsignedValue }
        var endTimestamp: UInt32? { values[253]?.unsignedValue }
        var elapsedSeconds: TimeInterval? { values[7]?.doubleValue.map { $0 / 1000 } }
        var distanceMeters: Double? { values[9]?.doubleValue.map { $0 / 100 } }
        var calories: Double? { values[11]?.doubleValue }
        var averageHeartRate: Double? { values[16]?.doubleValue }
        var maximumHeartRate: Double? { values[17]?.doubleValue }
        var sport: UInt8? { values[5]?.unsignedValue.map(UInt8.init) }
        var timerSeconds: TimeInterval? { values[8]?.doubleValue.map { $0 / 1000 } }
        var averageCadence: Double? { values[18]?.doubleValue }
        var averagePower: Double? { values[20]?.doubleValue }
        var climbMeters: Double? { values[22]?.doubleValue }
        var poolLengthMeters: Double? { values[44]?.doubleValue.map { $0 / 100 } }
    }

    private struct RecordDraft {
        let values: [UInt8: Scalar]
        var timestamp: UInt32? { values[253]?.unsignedValue }
        var latitude: Double? { values[0]?.doubleValue.map { $0 * 180 / 2_147_483_648 } }
        var longitude: Double? { values[1]?.doubleValue.map { $0 * 180 / 2_147_483_648 } }
        /// Newer Garmin watches write only the finer "enhanced" altitude.
        var elevation: Double? { (values[78] ?? values[2])?.doubleValue.map { $0 / 5 - 500 } }
        var heartRate: Double? { values[3]?.doubleValue }
        var cadence: Double? { values[4]?.doubleValue }
        var power: Double? { values[7]?.doubleValue }
    }

    private struct LapDraft {
        let values: [UInt8: Scalar]
        var startTimestamp: UInt32? { values[2]?.unsignedValue }
        var elapsedSeconds: TimeInterval? { values[7]?.doubleValue.map { $0 / 1000 } }
        var timerSeconds: TimeInterval? { values[8]?.doubleValue.map { $0 / 1000 } }
        var distanceMeters: Double? { values[9]?.doubleValue.map { $0 / 100 } }
    }

    private static func activityDetail(session: SessionDraft, laps: [LapDraft], records: [RecordDraft],
                                       startTimestamp: UInt32, elapsed: TimeInterval) -> CardioActivityDetail {
        var detail = CardioActivityDetail()
        if let timer = session.timerSeconds, timer > 0, elapsed - timer > 1 { detail.statedMovingSeconds = timer }
        detail.averageCadence = session.averageCadence.flatMap { $0 > 0 ? $0 : nil }
        detail.averagePower = session.averagePower.flatMap { $0 > 0 ? $0 : nil }
        detail.elevationGainMeters = session.climbMeters.flatMap { $0 > 0 ? $0 : nil }
        detail.poolLengthMeters = session.poolLengthMeters.flatMap { $0 > 0 ? $0 : nil }
        func points(_ value: (RecordDraft) -> Double?) -> [CardioSensorPoint] {
            records.compactMap { record in
                guard let v = value(record), let t = record.timestamp, t >= startTimestamp else { return nil }
                return CardioSensorPoint(t: Double(t - startTimestamp), value: v)
            }
        }
        // Zeros while coasting are real; a sensor that never moved is absent.
        let cadence = points(\.cadence), power = points(\.power)
        if cadence.contains(where: { $0.value > 0 }) { detail.cadence = cadence }
        if power.contains(where: { $0.value > 0 }) { detail.power = power }
        let own = laps.compactMap { lap -> CardioLap? in
            guard let start = lap.startTimestamp, start >= startTimestamp,
                  Double(start - startTimestamp) < elapsed, let seconds = lap.elapsedSeconds, seconds > 0 else { return nil }
            let from = Double(start - startTimestamp)
            return CardioLap(start: from, end: from + seconds, activeSeconds: lap.timerSeconds ?? seconds,
                             distanceMeters: lap.distanceMeters ?? 0)
        }
        // One lap is just the whole workout again.
        if own.count > 1 { detail.laps = own }
        return detail
    }

    private enum Scalar {
        case signed(Int64)
        case unsigned(UInt64)
        case floating(Double)
        case string(String)

        var unsignedValue: UInt32? {
            switch self {
            case .signed(let value): value >= 0 ? UInt32(exactly: value) : nil
            case .unsigned(let value): UInt32(exactly: value)
            case .floating(let value): UInt32(exactly: value)
            case .string: nil
            }
        }
        var doubleValue: Double? {
            switch self {
            case .signed(let value): Double(value)
            case .unsigned(let value): Double(value)
            case .floating(let value): value
            case .string: nil
            }
        }
    }

    private static func decodeScalar(_ bytes: [UInt8], baseType: UInt8,
                                     architecture: UInt8) -> Scalar? {
        let kind = baseType & 0x1F
        let littleEndian = baseType & 0x80 != 0 ? architecture == 0 : true
        switch kind {
        case 0, 2, 10, 13:
            guard let byte = bytes.first, byte != 0xFF,
                  !(kind == 10 && byte == 0) else { return nil }
            return .unsigned(UInt64(byte))
        case 1:
            guard let byte = bytes.first, byte != 0x7F else { return nil }
            return .signed(Int64(Int8(bitPattern: byte)))
        case 3:
            let value = readUInt16(bytes, at: 0, littleEndian: littleEndian)
            guard value != 0x7FFF else { return nil }
            return .signed(Int64(Int16(bitPattern: value)))
        case 4, 11:
            let value = readUInt16(bytes, at: 0, littleEndian: littleEndian)
            guard value != 0xFFFF, !(kind == 11 && value == 0) else { return nil }
            return .unsigned(UInt64(value))
        case 5:
            let value = readUInt32(bytes, at: 0, littleEndian: littleEndian)
            return value == 0x7FFF_FFFF ? nil : .signed(Int64(Int32(bitPattern: value)))
        case 6, 12:
            let value = readUInt32(bytes, at: 0, littleEndian: littleEndian)
            guard value != 0xFFFF_FFFF, !(kind == 12 && value == 0) else { return nil }
            return .unsigned(UInt64(value))
        case 7:
            return String(bytes: bytes.prefix { $0 != 0 }, encoding: .utf8).map(Scalar.string)
        case 8:
            return bytes.count >= 4 ? .floating(Double(Float(bitPattern: readUInt32(bytes, at: 0, littleEndian: littleEndian)))) : nil
        case 9:
            guard bytes.count >= 8 else { return nil }
            let bits = bytes.enumerated().reduce(into: UInt64(0)) { result, element in
                let shift = littleEndian ? element.offset * 8 : (7 - element.offset) * 8
                result |= UInt64(element.element) << UInt64(shift)
            }
            return .floating(Double(bitPattern: bits))
        default:
            return nil
        }
    }

    private static func cardioType(for sport: UInt8?) -> String {
        switch sport {
        case 1: CardioType.run.rawValue
        case 2: CardioType.cycle.rawValue
        case 5: CardioType.swim.rawValue
        case 6: CardioType.walk.rawValue
        case 12: CardioType.rowing.rawValue
        default: CardioType.other.rawValue
        }
    }

    private static func importedKind(for sport: UInt8?) -> String? {
        switch sport {
        case 1: ImportedWorkoutKind.running.rawValue
        case 2: ImportedWorkoutKind.cycling.rawValue
        case 5: ImportedWorkoutKind.swimming.rawValue
        case 6: ImportedWorkoutKind.walking.rawValue
        case 12: ImportedWorkoutKind.rowing.rawValue
        default: ImportedWorkoutKind.other.rawValue
        }
    }

    private static func sport(for raw: String) -> UInt8 {
        switch CardioType(rawValue: raw) {
        case .run: 1
        case .cycle: 2
        case .swim: 5
        case .walk: 6
        case .rowing: 12
        default: 0
        }
    }

    private static func average(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    /// FIT has no portable app-workout UUID. Derive a stable UUID from the
    /// session identity fields so importing the same file twice remains
    /// idempotent while sessions with identical metadata in one file remain
    /// distinct through their file-order index.
    private static func stableImportedID(index: Int, start: UInt32, end: UInt32,
                                        sport: UInt8?, distance: Double?, calories: Double?) -> UUID {
        let seed = ["cladiron-fit-v1", String(index), String(start), String(end),
                     String(sport ?? 0), String(distance ?? -1), String(calories ?? -1)]
            .joined(separator: "|")
        var first: UInt64 = 14_695_981_039_346_656_037
        var second: UInt64 = 10_995_116_282_114_630_141
        for byte in seed.utf8 {
            first ^= UInt64(byte)
            first &*= 1_099_511_628_211
            second ^= UInt64(byte) &+ 0x9D
            second &*= 1_405_861_558_103
        }
        var bytes = [UInt8](repeating: 0, count: 16)
        for offset in 0..<8 {
            bytes[offset] = UInt8((first >> UInt64(offset * 8)) & 0xFF)
            bytes[offset + 8] = UInt8((second >> UInt64(offset * 8)) & 0xFF)
        }
        // RFC 4122 version 5 / variant bits make the value recognizable as a
        // name-derived UUID without requiring CryptoKit in the core package.
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3],
                           bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11],
                           bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    private static func date(for timestamp: UInt32) -> Date {
        fitEpoch.addingTimeInterval(TimeInterval(timestamp))
    }

    private static func timestamp(_ date: Date) throws -> UInt32 {
        let seconds = date.timeIntervalSince(fitEpoch)
        guard seconds >= 0, seconds <= Double(UInt32.max) else { throw Error.dateOutOfRange }
        return UInt32(seconds.rounded())
    }

    private static func milliseconds(_ seconds: TimeInterval) -> UInt32 {
        UInt32(clamping: Int64((max(0, seconds) * 1000).rounded()))
    }

    private static func semicircles(_ degrees: Double) -> Int32 {
        Int32(clamping: Int64((degrees * 2_147_483_648 / 180).rounded()))
    }

    private static func scaledUInt32(_ value: Double?, scale: Double) -> UInt32 {
        guard let value else { return .max }
        return UInt32(clamping: Int64(max(0, (value * scale).rounded())))
    }

    private static func scaledUInt16(_ value: Double?, scale: Double) -> UInt16 {
        guard let value else { return .max }
        return UInt16(clamping: Int64(max(0, (value * scale).rounded())))
    }

    private static func u8(_ value: Double?) -> [UInt8] {
        [value.map { UInt8(clamping: Int($0.rounded())) } ?? 0xFF]
    }

    private static func u16(_ value: UInt16) -> [UInt8] {
        [UInt8(value & 0xFF), UInt8(value >> 8)]
    }

    private static func u32(_ value: UInt32) -> [UInt8] {
        [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF), UInt8((value >> 16) & 0xFF), UInt8(value >> 24)]
    }

    private static func sint32(_ value: Int32) -> [UInt8] { u32(UInt32(bitPattern: value)) }

    private static func invalidBytes(for field: Field) -> [UInt8] {
        switch field.baseType & 0x1F {
        case 5: return sint32(0x7FFF_FFFF)
        default: return Array(repeating: 0xFF, count: field.size)
        }
    }

    private static func readUInt16(_ bytes: [UInt8], at index: Int, littleEndian: Bool) -> UInt16 {
        guard index + 1 < bytes.count else { return 0 }
        if littleEndian { return UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8 }
        return UInt16(bytes[index]) << 8 | UInt16(bytes[index + 1])
    }

    private static func readUInt32(_ bytes: [UInt8], at index: Int, littleEndian: Bool) -> UInt32 {
        guard index + 3 < bytes.count else { return 0 }
        if littleEndian {
            return UInt32(bytes[index]) | UInt32(bytes[index + 1]) << 8 |
                UInt32(bytes[index + 2]) << 16 | UInt32(bytes[index + 3]) << 24
        }
        return UInt32(bytes[index]) << 24 | UInt32(bytes[index + 1]) << 16 |
            UInt32(bytes[index + 2]) << 8 | UInt32(bytes[index + 3])
    }

    /// The checksum the FIT standard defines (CRC-16/ARC).
    static func crc16(_ bytes: [UInt8]) -> UInt16 {
        bytes.reduce(0) { crc, byte in
            var value = crc ^ UInt16(byte)
            for _ in 0..<8 { value = value & 1 != 0 ? (value >> 1) ^ 0xA001 : value >> 1 }
            return value
        }
    }

    /// What Cladiron wrote up to 1.1.1352. It was not the standard one, so other
    /// apps refused those files, but people may still have them as backups.
    static func legacyCRC16(_ bytes: [UInt8]) -> UInt16 {
        let table: [UInt16] = [0x0000, 0xCC01, 0xD801, 0x1400, 0xF001, 0x3C00, 0x2800, 0xE401,
                               0xA001, 0x6C00, 0x7800, 0xB401, 0x5000, 0x9C01, 0x8801, 0x4400]
        var crc: UInt16 = 0
        for byte in bytes {
            crc = (crc >> 4) ^ table[Int(crc & 0x0F)]
            crc = (crc >> 4) ^ table[Int(crc & 0x0F)]
            crc ^= UInt16(byte)
        }
        return crc
    }
}
