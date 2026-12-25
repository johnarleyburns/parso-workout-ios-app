import CadenceCore
import CadenceFeatures
import Foundation

/// A triathlon or similar, one sport after another. Every leg is a workout of
/// its own; the time between two legs is the transition.
public struct MultisportRace: Codable, Equatable, Sendable {
    public struct Leg: Codable, Equatable, Sendable, Identifiable {
        public var type: CardioType
        public var start: Date
        public var end: Date
        public var meters: Double
        public var id: Date { start }
        public var seconds: TimeInterval { max(0, end.timeIntervalSince(start)) }
        public init(type: CardioType, start: Date, end: Date, meters: Double) {
            self.type = type
            self.start = start
            self.end = end
            self.meters = meters
        }
    }

    public let id: UUID
    public let kind: MultisportRaceKind
    /// nil swims in open water.
    public let poolLengthMeters: Double?
    public private(set) var legs: [Leg] = []
    /// Set while a leg is being recorded.
    public private(set) var legStart: Date?
    public private(set) var isEnded = false

    public init(id: UUID = UUID(), kind: MultisportRaceKind, poolLengthMeters: Double? = nil) {
        self.id = id
        self.kind = kind
        self.poolLengthMeters = poolLengthMeters
    }

    public var currentType: CardioType? { isEnded || legs.count >= kind.legs.count ? nil : kind.legs[legs.count] }
    public var nextType: CardioType? { legs.count + 1 < kind.legs.count ? kind.legs[legs.count + 1] : nil }
    public var isInTransition: Bool { !isEnded && legStart == nil && !legs.isEmpty && currentType != nil }
    public var isFinished: Bool { currentType == nil }
    public var reference: MultisportLegReference { .init(raceID: id, race: kind, legIndex: legs.count) }

    public mutating func beginLeg(at date: Date) {
        guard legStart == nil, currentType != nil else { return }
        legStart = date
    }

    public mutating func finishLeg(at date: Date, meters: Double) {
        guard let start = legStart, let type = currentType else { return }
        legs.append(Leg(type: type, start: start, end: max(start, date), meters: meters))
        legStart = nil
    }

    /// Takes back a leg that never got going.
    public mutating func cancelLeg() { legStart = nil }
    public mutating func end() { legStart = nil; isEnded = true }

    public var result: MultisportResult { MultisportResult(kind: kind, legs: legs) }

    public func spec(for type: CardioType) -> WorkoutConfigurationSpec {
        switch type {
        case .swim:
            return WorkoutConfigurationSpec(kind: .swim, location: poolLengthMeters.map { .pool(lapLength: $0) } ?? .openWater)
        case .cycle: return WorkoutConfigurationSpec(kind: .cycle, location: .outdoor)
        default: return WorkoutConfigurationSpec(kind: .run, location: .outdoor)
        }
    }
}

/// Legs, transitions and the total of a race.
public struct MultisportResult: Equatable, Sendable {
    public enum Row: Equatable, Sendable {
        case leg(MultisportRace.Leg)
        case transition(number: Int, seconds: TimeInterval)
    }
    public let kind: MultisportRaceKind
    public let legs: [MultisportRace.Leg]

    public init(kind: MultisportRaceKind, legs: [MultisportRace.Leg]) {
        self.kind = kind
        self.legs = legs.sorted { $0.start < $1.start }
    }

    public init?(workouts: [CardioWorkout], raceID: UUID) {
        let mine = workouts.filter { $0.deletedAt == nil && $0.activityDetail.multisport?.raceID == raceID }
        guard let kind = mine.first?.activityDetail.multisport?.race else { return nil }
        self.init(kind: kind, legs: mine.map {
            MultisportRace.Leg(type: $0.typeValue, start: $0.start, end: $0.end ?? $0.start, meters: $0.distance ?? 0)
        })
    }

    public var totalSeconds: TimeInterval {
        guard let first = legs.first, let last = legs.last else { return 0 }
        return max(0, last.end.timeIntervalSince(first.start))
    }

    public var rows: [Row] {
        legs.enumerated().flatMap { index, leg -> [Row] in
            guard index > 0 else { return [.leg(leg)] }
            return [.transition(number: index, seconds: max(0, leg.start.timeIntervalSince(legs[index - 1].end))), .leg(leg)]
        }
    }

    public static func name(_ kind: MultisportRaceKind) -> String {
        let bundle = FeatureLocalization.bundle
        switch kind {
        case .triathlon: return String(localized: "Triathlon", bundle: bundle)
        case .duathlon: return String(localized: "Duathlon", bundle: bundle)
        case .aquathlon: return String(localized: "Swim, then run", bundle: bundle)
        case .brick: return String(localized: "Bike, then run", bundle: bundle)
        }
    }
}
