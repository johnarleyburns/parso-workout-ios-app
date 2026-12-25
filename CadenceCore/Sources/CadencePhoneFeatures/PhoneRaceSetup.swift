import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation

/// What was picked before a triathlon on the phone.
public struct PhoneRaceSetup: Equatable, Sendable, Identifiable {
    public let id = UUID()
    public var kind: MultisportRaceKind
    /// nil swims in open water, measured by GPS.
    public var poolLengthMeters: Double?

    public init(kind: MultisportRaceKind = .triathlon, poolLengthMeters: Double? = nil) {
        self.kind = kind
        self.poolLengthMeters = poolLengthMeters
    }

    public var hasSwim: Bool { kind.legs.contains(.swim) }
    public var race: MultisportRace {
        MultisportRace(kind: kind, poolLengthMeters: hasSwim ? poolLengthMeters : nil)
    }
}

public enum PhoneRaceLeg {
    /// Everything but a pool swim is measured by GPS.
    public static func usesGPS(_ type: CardioType, poolLengthMeters: Double?) -> Bool {
        type != .swim || poolLengthMeters == nil
    }

    /// The finished leg as a workout of its own that knows its race. A pool swim
    /// is as long as the lengths counted.
    public static func finished(_ recorded: CardioWorkoutSummary, of race: MultisportRace,
                                poolLengths: Int) -> CardioWorkoutSummary {
        var summary = recorded
        var detail = summary.detail ?? CardioActivityDetail()
        detail.multisport = race.reference
        if summary.type == .swim, let pool = race.poolLengthMeters {
            detail.poolLengthMeters = pool
            summary.distanceMeters = Double(max(0, poolLengths)) * pool
        }
        summary.detail = detail
        return summary
    }
}
