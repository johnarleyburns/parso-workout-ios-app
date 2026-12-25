import Foundation

/// A pair of shoes or a bike whose distance someone wants to follow.
public struct GearItem: Codable, Equatable, Sendable, Identifiable {
    public enum Kind: String, Codable, CaseIterable, Sendable { case shoes, bike }
    public var id: UUID
    public var name: String
    public var kind: Kind
    /// Distance it already had when it was added.
    public var startingMeters: Double
    /// When to say it is worn; nil never does.
    public var replaceAtMeters: Double?
    public var isRetired: Bool
    /// New runs or rides use it without asking.
    public var isDefault: Bool
    /// When it became the default; earlier workouts are left alone.
    public var defaultSince: Date?

    public init(id: UUID = UUID(), name: String, kind: Kind, startingMeters: Double = 0,
                replaceAtMeters: Double? = nil, isRetired: Bool = false, isDefault: Bool = false,
                defaultSince: Date? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.startingMeters = startingMeters
        self.replaceAtMeters = replaceAtMeters
        self.isRetired = isRetired
        self.isDefault = isDefault
        self.defaultSince = defaultSince
    }

    public static func kind(for type: CardioType) -> Kind? {
        switch type {
        case .run, .walk: return .shoes
        case .cycle: return .bike
        default: return nil
        }
    }
}

/// The activity choices that travel with a backup.
public struct ActivityPreferencesSnapshot: Codable, Equatable, Sendable {
    public var splitCues: Bool
    public var hiddenRouteMeters: Double
    public var gear: [GearItem]
    /// Distance to reach each week, by `CardioType` raw value. Optional, like the
    /// plan, so choices saved before these existed still load.
    public var weeklyGoals: [String: Double]?
    public var racePlan: RacePlan?
    public init(splitCues: Bool = true, hiddenRouteMeters: Double = 200, gear: [GearItem] = [],
                weeklyGoals: [String: Double]? = nil, racePlan: RacePlan? = nil) {
        self.splitCues = splitCues
        self.hiddenRouteMeters = hiddenRouteMeters
        self.gear = gear
        self.weeklyGoals = weeklyGoals
        self.racePlan = racePlan
    }
}
