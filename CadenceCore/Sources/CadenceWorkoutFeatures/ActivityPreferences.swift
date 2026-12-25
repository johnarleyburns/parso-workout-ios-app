import CadenceCore
import CadenceFeatures
import Foundation
import Observation

/// Choices about runs, rides and swims: split announcements, how much of a route
/// to hide when sharing, and shoes and bikes.
@Observable
public final class ActivityPreferences {
    @MainActor public static let shared = ActivityPreferences()
    public static let key = "settings.activityPreferences"

    @ObservationIgnored private let defaults: DefaultsStoring

    public var splitCues: Bool { didSet { save() } }
    public var hiddenRouteMeters: Double { didSet { save() } }
    public private(set) var gear: [GearItem]

    public init(defaults: DefaultsStoring = UserDefaults.standard) {
        self.defaults = defaults
        let stored = Self.load(defaults)
        splitCues = stored.splitCues
        hiddenRouteMeters = stored.hiddenRouteMeters
        gear = stored.gear
    }

    public static func load(_ defaults: DefaultsStoring = UserDefaults.standard) -> ActivityPreferencesSnapshot {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(ActivityPreferencesSnapshot.self, from: $0) }
            ?? ActivityPreferencesSnapshot()
    }

    public var snapshot: ActivityPreferencesSnapshot {
        ActivityPreferencesSnapshot(splitCues: splitCues, hiddenRouteMeters: hiddenRouteMeters, gear: gear)
    }

    public func apply(_ snapshot: ActivityPreferencesSnapshot) {
        gear = snapshot.gear.filter { !$0.name.isEmpty }
        splitCues = snapshot.splitCues
        hiddenRouteMeters = snapshot.hiddenRouteMeters
    }

    /// Reads the stored values again, after a backup was restored.
    public func reload() { apply(Self.load(defaults)) }

    // MARK: Gear

    public func activeGear(for type: CardioType) -> [GearItem] {
        guard let kind = GearItem.kind(for: type) else { return [] }
        return gear.filter { $0.kind == kind && !$0.isRetired }
    }

    public func defaultGearID(for type: CardioType) -> UUID? {
        activeGear(for: type).first(where: \.isDefault)?.id
    }

    /// Adds or replaces an item. Only one item of a kind is the default.
    public func saveGear(_ item: GearItem) {
        if item.isDefault {
            for i in gear.indices where gear[i].kind == item.kind { gear[i].isDefault = false }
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
