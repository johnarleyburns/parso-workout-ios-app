import Foundation

/// One workout as totals need it; kept small so a long history adds up quickly.
public struct DistanceEntry: Equatable, Sendable {
    public var type: CardioType
    public var start: Date
    public var meters: Double
    public var movingSeconds: TimeInterval
    public var gearID: UUID?
    public init(type: CardioType, start: Date, meters: Double, movingSeconds: TimeInterval, gearID: UUID? = nil) {
        self.type = type
        self.start = start
        self.meters = meters
        self.movingSeconds = movingSeconds
        self.gearID = gearID
    }

    public init(_ workout: CardioWorkout) {
        let detail = workout.activityDetail
        self.init(type: workout.typeValue, start: workout.start, meters: workout.distance ?? 0,
                  movingSeconds: detail.movingSeconds(elapsed: workout.duration), gearID: detail.gearID)
    }
}

public struct DistanceTotal: Equatable, Sendable, Identifiable {
    /// First day of the week, month or year.
    public let start: Date
    public let meters: Double
    public let movingSeconds: TimeInterval
    public let count: Int
    public var id: Date { start }
}

public enum DistanceTotals {
    public enum Period: String, CaseIterable, Sendable, Identifiable {
        case week, month, year
        public var id: String { rawValue }
        var component: Calendar.Component {
            switch self {
            case .week: return .weekOfYear
            case .month: return .month
            case .year: return .year
            }
        }
        /// How many bars read well on a phone.
        public var barCount: Int { self == .week ? 12 : self == .month ? 12 : 5 }
    }

    /// The sports someone has distance in, most used first.
    public static func sports(in entries: [DistanceEntry]) -> [CardioType] {
        var meters: [CardioType: Int] = [:]
        for entry in entries where entry.meters > 0 { meters[entry.type, default: 0] += 1 }
        return meters.sorted { ($0.value, $1.key.rawValue) > ($1.value, $0.key.rawValue) }.map(\.key)
    }

    /// The latest periods, oldest first, with empty ones at zero.
    public static func series(_ entries: [DistanceEntry], type: CardioType, period: Period, count: Int? = nil,
                              now: Date = Date(), calendar: Calendar = .current) -> [DistanceTotal] {
        series(entries.filter { $0.type == type }, period: period, count: count, now: now, calendar: calendar)
    }

    /// The same for entries of any sport together, such as whole races.
    public static func series(_ entries: [DistanceEntry], period: Period, count: Int? = nil,
                              now: Date = Date(), calendar: Calendar = .current) -> [DistanceTotal] {
        guard let current = calendar.dateInterval(of: period.component, for: now)?.start else { return [] }
        let count = count ?? period.barCount
        let starts = (0..<count).reversed().compactMap { back -> Date? in
            calendar.date(byAdding: period.component, value: -back, to: current)
                .flatMap { calendar.dateInterval(of: period.component, for: $0)?.start }
        }
        var sums: [Date: (Double, TimeInterval, Int)] = [:]
        for entry in entries where entry.start >= (starts.first ?? now) {
            guard let start = calendar.dateInterval(of: period.component, for: entry.start)?.start else { continue }
            let old = sums[start] ?? (0, 0, 0)
            sums[start] = (old.0 + entry.meters, old.1 + entry.movingSeconds, old.2 + 1)
        }
        return starts.map { start in
            let sum = sums[start] ?? (0, 0, 0)
            return DistanceTotal(start: start, meters: sum.0, movingSeconds: sum.1, count: sum.2)
        }
    }

    public static func current(_ entries: [DistanceEntry], type: CardioType, period: Period,
                               now: Date = Date(), calendar: Calendar = .current) -> DistanceTotal? {
        series(entries, type: type, period: period, count: 1, now: now, calendar: calendar).first
    }

    /// Distance on a pair of shoes or a bike, with what it already had.
    public static func meters(on gear: GearItem, in entries: [DistanceEntry]) -> Double {
        entries.reduce(gear.startingMeters) { $1.gearID == gear.id ? $0 + $1.meters : $0 }
    }
}

/// The fastest time over a distance and the workout it happened in.
public struct BestEffortRecord: Equatable, Sendable, Identifiable {
    public let distance: BestEffortDistance
    public let seconds: TimeInterval
    public let workoutID: UUID
    public let date: Date
    public var id: BestEffortDistance { distance }
}

public enum BestEffortRecords {
    public static func fastest(_ runs: [(id: UUID, date: Date, efforts: [String: TimeInterval])]) -> [BestEffortRecord] {
        BestEffortDistance.allCases.compactMap { distance in
            let best = runs.compactMap { run in
                run.efforts[distance.rawValue].map { (run: run, seconds: $0) }
            }.min { ($0.seconds, $0.run.date) < ($1.seconds, $1.run.date) }
            return best.map { BestEffortRecord(distance: distance, seconds: $0.seconds, workoutID: $0.run.id, date: $0.run.date) }
        }
    }
}
