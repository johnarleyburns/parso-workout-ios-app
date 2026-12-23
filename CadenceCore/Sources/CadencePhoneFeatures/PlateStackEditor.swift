import Foundation
import CadenceCore
import CadenceWorkoutFeatures

/// One standard plate denomination and how many plates of it are loaded on
/// each side of the bar.
public struct PlateStackCount: Equatable, Sendable, Identifiable {
    public let weight: Decimal
    public var count: Int

    public var id: Decimal { weight }

    public init(weight: Decimal, count: Int = 0) {
        self.weight = weight
        self.count = count
    }
}

/// Interactive plate calculator for the live strength set card. The displayed
/// target weight is the total bar + plates weight; standard plates are entered
/// per side and closing the screen writes the combined plate load back to the
/// set draft.
public struct PlateStackEditor: Equatable, Sendable {
    public let unit: MeasurementUnitPreference
    public let barDisplay: Decimal
    public var counts: [PlateStackCount]

    public init(unit: MeasurementUnitPreference,
                barWeightKg: Double,
                targetTotalDisplay: Double) {
        self.unit = unit
        let bar = WorkoutMath.display(barWeightKg, in: unit)
        let barDecimal = Self.decimal(bar)
        self.barDisplay = barDecimal
        let weights = Self.standardWeights(unit: unit)
        let pairs = weights.map { PlatePairInventory(weight: $0, count: 20) }
        let target = Self.decimal(targetTotalDisplay)
        let result = PlateLoadSolver.solve(targetTotal: max(target, barDecimal),
                                           barWeight: barDecimal,
                                           pairs: pairs)
        let selected: [Decimal]
        switch result {
        case .exact(let option):
            selected = option.perSidePlates
        case .approximate(let lower, let upper):
            selected = (lower ?? upper)?.perSidePlates ?? []
        case .invalid:
            selected = []
        }
        var editable = weights.map { PlateStackCount(weight: $0) }
        for plate in selected {
            if let index = editable.firstIndex(where: { $0.weight == plate }) {
                editable[index].count += 1
            }
        }
        self.counts = editable
    }

    public static func standardWeights(unit: MeasurementUnitPreference) -> [Decimal] {
        switch unit {
        case .pounds:
            return [decimal(45), decimal(35), decimal(25), decimal(10), decimal(5), decimal(2.5)]
        case .kilograms:
            return [decimal(25), decimal(20), decimal(15), decimal(10), decimal(5),
                    decimal(2.5), decimal(1.25)]
        }
    }

    /// Combined plates across both sides, in the display unit (what the set
    /// entry stores for a barbell).
    public var rawPlateLoadDisplay: Decimal {
        counts.reduce(Decimal.zero) { total, row in
            total + row.weight * Decimal(row.count * 2)
        }
    }

    /// Total weight shown to the athlete: bar + both sides' plates.
    public var totalDisplay: Decimal {
        barDisplay + rawPlateLoadDisplay
    }

    public var perSidePlateList: [Decimal] {
        counts.flatMap { row in
            Array(repeating: row.weight, count: row.count)
        }.sorted(by: >)
    }

    @discardableResult
    public mutating func adjust(weight: Decimal, by delta: Int) -> Bool {
        guard delta != 0,
              let index = counts.firstIndex(where: { $0.weight == weight }) else { return false }
        let next = min(20, max(0, counts[index].count + delta))
        guard next != counts[index].count else { return false }
        counts[index].count = next
        return true
    }

    private static func decimal(_ value: Double) -> Decimal {
        Decimal(string: String(format: "%.4f", value)) ?? Decimal(0)
    }
}
