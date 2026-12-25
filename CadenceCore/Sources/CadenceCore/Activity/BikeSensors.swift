import Foundation

/// Readings of one bike sensor through a ride, thinned to one every few seconds.
public struct SensorSeries: Codable, Equatable, Sendable {
    public private(set) var points: [CardioSensorPoint] = []
    private var sum = 0.0
    private var count = 0
    private var spacing: TimeInterval = 5
    /// Enough for a chart, and small enough to send from the Watch.
    static let limit = 400

    public init() {}

    /// Coasting reads zero; like bike computers, the average leaves it out.
    public mutating func add(_ value: Double, at t: TimeInterval) {
        guard value.isFinite, value >= 0, t >= 0 else { return }
        if value > 0 { sum += value; count += 1 }
        if let last = points.last, t - last.t < spacing { return }
        points.append(CardioSensorPoint(t: t, value: value))
        if points.count > Self.limit {
            points = points.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
            spacing *= 2
        }
    }

    public var average: Double? { count > 0 ? sum / Double(count) : nil }
}

/// Turns Bluetooth messages from cadence, speed and power sensors into numbers.
/// Formats: Bluetooth SIG Cycling Speed and Cadence, and Cycling Power, services.
public struct BikeSensorDecoder: Sendable {
    public struct Reading: Equatable, Sendable {
        public var cadence: Double?
        public var power: Double?
        public init(cadence: Double? = nil, power: Double? = nil) {
            self.cadence = cadence
            self.power = power
        }
    }

    private var lastCrank: (turns: UInt16, time: UInt16)?
    private var lastTurn: Date?

    public init() {}

    /// Cycling Speed and Cadence measurement, 0x2A5B.
    public mutating func speedAndCadence(_ data: Data, now: Date = Date()) -> Reading {
        let bytes = [UInt8](data)
        guard let flags = bytes.first else { return Reading() }
        // Wheel turns come first when present: 4 bytes of count, 2 of time.
        let offset = flags & 1 != 0 ? 7 : 1
        guard flags & 2 != 0 else { return Reading() }
        return Reading(cadence: cadence(bytes, at: offset, now: now))
    }

    /// Cycling Power measurement, 0x2A63.
    public mutating func power(_ data: Data, now: Date = Date()) -> Reading {
        let bytes = [UInt8](data)
        guard bytes.count >= 4 else { return Reading() }
        let flags = UInt16(bytes[0]) | UInt16(bytes[1]) << 8
        let watts = Double(Int16(bitPattern: UInt16(bytes[2]) | UInt16(bytes[3]) << 8))
        var offset = 4
        if flags & 0x01 != 0 { offset += 1 }
        if flags & 0x04 != 0 { offset += 2 }
        if flags & 0x10 != 0 { offset += 6 }
        return Reading(cadence: flags & 0x20 != 0 ? cadence(bytes, at: offset, now: now) : nil, power: max(0, watts))
    }

    private mutating func cadence(_ bytes: [UInt8], at offset: Int, now: Date) -> Double? {
        guard bytes.count >= offset + 4 else { return nil }
        let turns = UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8
        let time = UInt16(bytes[offset + 2]) | UInt16(bytes[offset + 3]) << 8
        defer { lastCrank = (turns, time) }
        guard let last = lastCrank else { lastTurn = now; return nil }
        // Both counters wrap around.
        let newTurns = turns &- last.turns, ticks = time &- last.time
        guard newTurns > 0, ticks > 0 else {
            // The same message repeats while the crank stands still.
            return now.timeIntervalSince(lastTurn ?? now) > 3 ? 0 : nil
        }
        lastTurn = now
        let rpm = Double(newTurns) * 60 * 1_024 / Double(ticks)
        return rpm <= 220 ? rpm : nil
    }
}
