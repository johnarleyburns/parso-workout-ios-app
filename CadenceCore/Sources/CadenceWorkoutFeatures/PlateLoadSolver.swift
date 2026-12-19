import CadenceCore
import Foundation

/// One physical pair of plates available for a lift.
public struct PlatePairInventory: Equatable, Sendable, Codable {
    public let weight: Decimal
    public let count: Int

    public init(weight: Decimal, count: Int) {
        self.weight = weight
        self.count = max(0, count)
    }
}

public struct PlateLoadOption: Equatable, Sendable {
    public let barWeight: Decimal
    public let plateTotal: Decimal
    public let perSidePlates: [Decimal]
    public let perSideTotal: Decimal
    public var effectiveTotal: Decimal { barWeight + plateTotal }
}

public enum PlateLoadError: String, Equatable, Sendable {
    case negativeTarget
    case barExceedsTarget
    case invalidInput
}

public enum PlateLoadOutcome: Equatable, Sendable {
    case exact(PlateLoadOption)
    case approximate(lower: PlateLoadOption?, upper: PlateLoadOption?)
    case invalid(PlateLoadError)

    public var selectedOption: PlateLoadOption? {
        if case .exact(let option) = self { return option }
        return nil
    }
}

/// Exact bounded subset-sum plate solver. All arithmetic uses Decimal values
/// converted to integer thousandths of the selected display unit, so kg and lb
/// plates are never mixed and floating-point drift cannot change a tie.
public enum PlateLoadSolver {
    private static let scale: Decimal = 1000

    public static func solve(targetTotal: Decimal,
                             barWeight: Decimal,
                             pairs: [PlatePairInventory]) -> PlateLoadOutcome {
        guard targetTotal.isFinite, barWeight.isFinite, barWeight >= 0,
              targetTotal >= 0 else { return .invalid(.invalidInput) }
        guard targetTotal >= barWeight else { return .invalid(.barExceedsTarget) }
        guard let targetUnits = units(targetTotal),
              let barUnits = units(barWeight) else { return .invalid(.invalidInput) }
        let needed = targetUnits - barUnits
        guard needed >= 0 else { return .invalid(.barExceedsTarget) }

        var physicalPairs: [Decimal] = []
        for pair in pairs where pair.count > 0 && pair.weight > 0 && pair.weight.isFinite {
            for _ in 0..<min(pair.count, 200) { physicalPairs.append(pair.weight) }
        }
        physicalPairs.sort(by: >)

        // Sum of combined plate weight (both sides) -> per-side plate list.
        var reachable: [Int64: [Decimal]] = [0: []]
        for weight in physicalPairs {
            guard let pairUnits = units(weight * 2) else { continue }
            let snapshot = reachable
            for (sum, plates) in snapshot {
                let candidateSum = sum + pairUnits
                let candidate = plates + [weight]
                if let existing = reachable[candidateSum] {
                    if isBetter(candidate, than: existing) {
                        reachable[candidateSum] = candidate
                    }
                } else {
                    reachable[candidateSum] = candidate
                }
            }
        }

        func option(for units: Int64, plates: [Decimal]) -> PlateLoadOption {
            let perSide = plates.reduce(Decimal.zero, +)
            return PlateLoadOption(
                barWeight: barWeight,
                plateTotal: Decimal(Int(units)) / scale,
                perSidePlates: plates,
                perSideTotal: perSide)
        }

        if let exact = reachable[needed] {
            return .exact(option(for: needed, plates: exact))
        }
        let lowerKey = reachable.keys.filter { $0 < needed }.max()
        let upperKey = reachable.keys.filter { $0 > needed }.min()
        let lower = lowerKey.flatMap { key in reachable[key].map { option(for: key, plates: $0) } }
        let upper = upperKey.flatMap { key in reachable[key].map { option(for: key, plates: $0) } }
        return .approximate(lower: lower, upper: upper)
    }

    public static func option(targetTotal: Decimal, barWeight: Decimal,
                              pairs: [PlatePairInventory],
                              plateTotal: Decimal) -> PlateLoadOption? {
        guard case .approximate(let lower, let upper) = solve(targetTotal: targetTotal,
                                                             barWeight: barWeight,
                                                             pairs: pairs) else { return nil }
        if lower?.plateTotal == plateTotal { return lower }
        if upper?.plateTotal == plateTotal { return upper }
        return nil
    }

    private static func units(_ value: Decimal) -> Int64? {
        var scaled = value * scale
        var rounded = Decimal()
        NSDecimalRound(&rounded, &scaled, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        let intValue = number.int64Value
        guard Double(intValue) == number.doubleValue else { return nil }
        return intValue
    }

    /// Fewest plates per side; ties prefer the lexicographically larger list in
    /// descending denomination order (for example [45, 5] over [25, 25]).
    private static func isBetter(_ candidate: [Decimal], than existing: [Decimal]) -> Bool {
        if candidate.count != existing.count { return candidate.count < existing.count }
        for (lhs, rhs) in zip(candidate, existing) where lhs != rhs {
            return lhs > rhs
        }
        return false
    }
}

/// Device-local confirmed inventories keyed by equipment profile and unit.
public struct PlateInventory: Equatable, Sendable, Codable {
    public let profileID: String
    public let unit: MeasurementUnitPreference
    public let pairs: [PlatePairInventory]
    public let confirmed: Bool
    public let barWeight: Decimal?

    public init(profileID: String, unit: MeasurementUnitPreference,
                pairs: [PlatePairInventory], confirmed: Bool,
                barWeight: Decimal? = nil) {
        self.profileID = profileID
        self.unit = unit
        self.pairs = pairs
        self.confirmed = confirmed
        self.barWeight = barWeight
    }

    public static func example(profileID: String, unit: MeasurementUnitPreference) -> PlateInventory {
        let weights: [Decimal] = unit == .pounds
            ? [45, 25, 10, 5, Decimal(string: "2.5")!] : [25, 20, 15, 10, 5, Decimal(string: "2.5")!, Decimal(string: "1.25")!]
        return PlateInventory(
            profileID: profileID,
            unit: unit,
            pairs: weights.map { PlatePairInventory(weight: $0, count: 1) },
            confirmed: false,
            barWeight: nil)
    }
}

public struct PlateInventoryStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private func key(profileID: String, unit: MeasurementUnitPreference) -> String {
        "plateInventory.\(profileID).\(unit.rawValue)"
    }

    public func load(profileID: String, unit: MeasurementUnitPreference) -> PlateInventory? {
        guard let data = defaults.data(forKey: key(profileID: profileID, unit: unit)) else { return nil }
        return try? JSONDecoder().decode(PlateInventory.self, from: data)
    }

    public func save(_ inventory: PlateInventory) {
        guard let data = try? JSONEncoder().encode(inventory) else { return }
        defaults.set(data, forKey: key(profileID: inventory.profileID, unit: inventory.unit))
    }
}
