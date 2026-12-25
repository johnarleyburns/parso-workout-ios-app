import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Plate-aware stepping for the strength set card (SPEC §4.6, §5 rule 3).
/// The entered weight keeps the app's existing load-accounting semantics: for
/// a barbell it is the plate load and the bar is added for loadability.
public enum PlateAwareWeightStepper {
    public static func defaultIncrement(for unit: MeasurementUnitPreference) -> Double {
        unit == .pounds ? 5 : 2.5
    }

    /// Returns the next (direction > 0) or previous (direction < 0) entered
    /// weight in the display unit. A confirmed plate inventory moves to the
    /// nearest actually loadable total; otherwise the existing default
    /// increment is used.
    public static func nextWeight(current: Double,
                                  direction: Int,
                                  unit: MeasurementUnitPreference,
                                  isBarbell: Bool,
                                  barWeightKg: Double?,
                                  inventory: PlateInventory?) -> Double {
        guard direction != 0 else { return current }
        let step = defaultIncrement(for: unit)
        let fallback = max(0, current + Double(direction > 0 ? 1 : -1) * step)
        guard isBarbell, let inventory, inventory.confirmed, inventory.unit == unit else {
            return fallback
        }
        let barDisplay = WorkoutMath.display(barWeightKg ?? 0, in: unit)
        let barDecimal = decimal(barDisplay)
        let currentDecimal = decimal(current)
        let targetTotal = currentDecimal + barDecimal
        let totals = reachableTotals(barWeight: barDecimal, pairs: inventory.pairs)
        let epsilon = decimal(0.0001)
        if direction > 0 {
            guard let next = totals.first(where: { $0 > targetTotal + epsilon }) else {
                return current
            }
            return max(0, double(next - barDecimal))
        }
        guard let previous = totals.last(where: { $0 < targetTotal - epsilon }) else {
            return 0
        }
        return max(0, double(previous - barDecimal))
    }

    /// All loadable totals (bar + both sides' plates) for a matched-pair
    /// inventory. Mirrors `PlateLoadSolver`'s pair accounting (each pair is one
    /// plate on each side, so it adds twice its denomination).
    public static func reachableTotals(barWeight: Decimal,
                                       pairs: [PlatePairInventory]) -> [Decimal] {
        var sums: Set<Decimal> = [0]
        for pair in pairs where pair.count > 0 && pair.weight > 0 && pair.weight.isFinite {
            let delta = pair.weight * 2
            for _ in 0..<min(pair.count, 200) {
                let snapshot = sums
                for sum in snapshot { sums.insert(sum + delta) }
            }
        }
        return sums.map { barWeight + $0 }.sorted()
    }

    private static func decimal(_ value: Double) -> Decimal {
        Decimal(string: String(format: "%.4f", value)) ?? Decimal(0)
    }

    private static func double(_ value: Decimal) -> Double {
        NSDecimalNumber(decimal: value).doubleValue
    }
}

/// Editable state behind the live strength set card. Kept in the headless
/// package so the plate-aware weight step and rep bounds are testable.
public struct StrengthFocusDraft: Equatable, Sendable {
    public var exerciseID: UUID
    public var editingSetID: UUID?
    public var weight: Double
    public var reps: Int
    public var hasExplicitWeight: Bool
    public var bodyweight: Bool
    public var nonWeighted: Bool
    public var performerID: UUID?
    public var setNumber: Int
    public var setTotal: Int
    public var isBarbell: Bool
    public var barWeightKg: Double?
    public var effort: Double?
    public var effortMode: WatchEffortMode
    public var unit: MeasurementUnitPreference

    public init(exerciseID: UUID,
                editingSetID: UUID?,
                weight: Double,
                reps: Int,
                hasExplicitWeight: Bool,
                bodyweight: Bool,
                nonWeighted: Bool,
                performerID: UUID?,
                setNumber: Int,
                setTotal: Int,
                isBarbell: Bool,
                barWeightKg: Double?,
                effort: Double?,
                effortMode: WatchEffortMode,
                unit: MeasurementUnitPreference) {
        self.exerciseID = exerciseID
        self.editingSetID = editingSetID
        self.weight = ExpandedSetDraftModel.clampWeight(weight)
        self.reps = min(max(reps, ExpandedSetDraftModel.minReps), ExpandedSetDraftModel.maxReps)
        self.hasExplicitWeight = hasExplicitWeight
        self.bodyweight = bodyweight
        self.nonWeighted = nonWeighted
        self.performerID = performerID
        self.setNumber = setNumber
        self.setTotal = setTotal
        self.isBarbell = isBarbell
        self.barWeightKg = barWeightKg
        self.effort = effort
        self.effortMode = effortMode
        self.unit = unit
    }

    /// Selects an effort for the set being entered; the same choice again clears it.
    public mutating func toggleEffort(_ choice: RestEffortChoice) {
        effort = effort.flatMap(RestEffortChoice.choice(forRPE:)) == choice ? nil : choice.rpeValue
    }

    public var weightDisplayText: String {
        ExpandedSetDraftModel.displayWeightText(
            weight, hasExplicitEntry: hasExplicitWeight, bodyweight: bodyweight)
    }

    /// Bar weight in the display unit (0 for non-barbell movements).
    public var barDisplayWeight: Double {
        isBarbell ? WorkoutMath.display(barWeightKg ?? 0, in: unit) : 0
    }

    /// The athlete-facing load: for barbell movements the stored draft weight
    /// is the combined plate load, so the displayed number adds the bar.
    public var totalWeight: Double {
        weight + barDisplayWeight
    }

    public var totalWeightDisplayText: String {
        if isBarbell, weight <= 0, !hasExplicitWeight, !bodyweight { return "" }
        // Plates and a 45 lb bar are each rounded, so 80 kg adds up to 80.01.
        let tidy = (totalWeight * 20).rounded() / 20
        return ExpandedSetDraftModel.displayWeightText(
            abs(tidy - totalWeight) < 0.02 ? tidy : totalWeight,
            hasExplicitEntry: hasExplicitWeight, bodyweight: bodyweight)
    }

    public var canonicalWeightKg: Double {
        WorkoutMath.canonical(weight, from: unit)
    }

    public mutating func adjustWeight(direction: Int, inventory: PlateInventory?) {
        guard !nonWeighted, direction != 0 else { return }
        weight = ExpandedSetDraftModel.clampWeight(PlateAwareWeightStepper.nextWeight(
            current: weight, direction: direction, unit: unit,
            isBarbell: isBarbell, barWeightKg: barWeightKg, inventory: inventory))
        hasExplicitWeight = true
    }

    public mutating func setWeight(_ value: Double) {
        weight = ExpandedSetDraftModel.clampWeight(value)
        hasExplicitWeight = true
    }

    public mutating func adjustReps(by delta: Int) {
        guard delta != 0 else { return }
        reps = min(max(reps + delta, ExpandedSetDraftModel.minReps),
                   ExpandedSetDraftModel.maxReps)
    }

    public mutating func setReps(_ value: Int) {
        reps = min(max(value, ExpandedSetDraftModel.minReps), ExpandedSetDraftModel.maxReps)
    }
}

public enum StrengthKeypadMode: String, Equatable, Sendable {
    case weight
    case reps
}

/// Numeric keypad state for the weight/reps edit sheet (SPEC §4.6 Edit).
public struct StrengthKeypadModel: Equatable, Sendable {
    public var mode: StrengthKeypadMode
    public var entry: String

    public init(mode: StrengthKeypadMode, entry: String = "") {
        self.mode = mode
        self.entry = entry
    }

    public mutating func tap(_ key: String) {
        if key == "⌫" || key == "back" {
            if !entry.isEmpty { entry.removeLast() }
            return
        }
        if key == "." {
            guard mode == .weight, !entry.contains(".") else { return }
            entry += entry.isEmpty ? "0." : "."
            return
        }
        guard key.count == 1, let char = key.first, char.isNumber else { return }
        switch mode {
        case .weight:
            if entry == "0" { entry = key } else if entry.count < 6 { entry += key }
        case .reps:
            if entry == "0" { entry = key } else if entry.count < 3 { entry += key }
        }
    }

    public mutating func switchMode(_ newMode: StrengthKeypadMode) {
        guard newMode != mode else { return }
        mode = newMode
        entry = ""
    }

    public mutating func setEntry(_ value: String) {
        switch mode {
        case .weight:
            let filtered = value.filter { $0.isNumber || $0 == "." }
            entry = String(filtered.prefix(6))
        case .reps:
            entry = String(value.filter(\.isNumber).prefix(3))
        }
    }

    public var weightValue: Double? {
        guard !entry.isEmpty, entry != "." else { return nil }
        let cleaned = entry.hasSuffix(".") ? String(entry.dropLast()) : entry
        guard !cleaned.isEmpty, let value = Double(cleaned),
              value.isFinite, value >= 0,
              value <= ExpandedSetDraftModel.maxWeight else { return nil }
        return value
    }

    public var repsValue: Int? {
        guard let value = Int(entry), (ExpandedSetDraftModel.minReps...ExpandedSetDraftModel.maxReps).contains(value) else {
            return nil
        }
        return value
    }
}
