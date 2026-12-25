import CadenceCore
import CadenceFeatures
import Foundation
import Observation

/// Choices about runs, rides and swims: split announcements, how much of a route
/// to hide when sharing, shoes and bikes, weekly distance goals and the race plan.
@Observable
public final class ActivityPreferences {
    @MainActor public static let shared = ActivityPreferences()
    public static let key = "settings.activityPreferences"

    @ObservationIgnored private let defaults: DefaultsStoring

    public var splitCues: Bool { didSet { save() } }
    public var hiddenRouteMeters: Double { didSet { save() } }
    public private(set) var gear: [GearItem]
    /// Meters a week, by sport.
    public private(set) var weeklyGoals: [String: Double]
    public var racePlan: RacePlan? { didSet { save() } }

    public init(defaults: DefaultsStoring = UserDefaults.standard) {
        self.defaults = defaults
        let stored = Self.load(defaults)
        splitCues = stored.splitCues
        hiddenRouteMeters = stored.hiddenRouteMeters
        gear = stored.gear
        weeklyGoals = stored.weeklyGoals ?? [:]
        racePlan = stored.racePlan
    }

    public static func load(_ defaults: DefaultsStoring = UserDefaults.standard) -> ActivityPreferencesSnapshot {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(ActivityPreferencesSnapshot.self, from: $0) }
            ?? ActivityPreferencesSnapshot()
    }

    public var snapshot: ActivityPreferencesSnapshot {
        ActivityPreferencesSnapshot(splitCues: splitCues, hiddenRouteMeters: hiddenRouteMeters, gear: gear,
                                    weeklyGoals: weeklyGoals.isEmpty ? nil : weeklyGoals, racePlan: racePlan)
    }

    public func apply(_ snapshot: ActivityPreferencesSnapshot) {
        gear = snapshot.gear.filter { !$0.name.isEmpty }
        weeklyGoals = (snapshot.weeklyGoals ?? [:]).filter { $0.value > 0 }
        racePlan = snapshot.racePlan
        splitCues = snapshot.splitCues
        hiddenRouteMeters = snapshot.hiddenRouteMeters
    }

    /// Reads the stored values again, after a backup was restored.
    public func reload() { apply(Self.load(defaults)) }

    // MARK: Goals

    public func weeklyGoal(for type: CardioType) -> Double? { weeklyGoals[type.rawValue] }

    /// Zero or nil takes the goal away.
    public func setWeeklyGoal(_ meters: Double?, for type: CardioType) {
        weeklyGoals[type.rawValue] = meters.flatMap { $0 > 0 ? $0 : nil }
        save()
    }

    // MARK: Gear

    public func activeGear(for type: CardioType) -> [GearItem] {
        guard let kind = GearItem.kind(for: type) else { return [] }
        return gear.filter { $0.kind == kind && !$0.isRetired }
    }

    public func defaultGearID(for type: CardioType) -> UUID? {
        activeGear(for: type).first(where: \.isDefault)?.id
    }

    /// Adds or replaces an item. Only one item of a kind is the default.
    public func saveGear(_ item: GearItem, now: Date = Date()) {
        var item = item
        if item.isRetired { item.isDefault = false }
        let wasDefault = gear.first { $0.id == item.id }?.isDefault == true
        if !item.isDefault { item.defaultSince = nil } else if !wasDefault || item.defaultSince == nil { item.defaultSince = now }
        if item.isDefault {
            for i in gear.indices where gear[i].kind == item.kind && gear[i].id != item.id {
                gear[i].isDefault = false
                gear[i].defaultSince = nil
            }
        }
        if let i = gear.firstIndex(where: { $0.id == item.id }) { gear[i] = item } else { gear.append(item) }
        save()
    }

    public func deleteGear(_ id: UUID) {
        gear.removeAll { $0.id == id }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: Self.key)
    }
}
