import CadenceCore
import CadenceFeatures
import Foundation

/// The distances offered before a run, walk or ride.
public struct CardioGoalPreset: Equatable, Sendable, Identifiable {
    public let title: String
    public let meters: Double
    public var id: Double { meters }

    /// Whether a distance goal makes sense for the activity.
    public static func offersDistance(_ type: CardioType) -> Bool {
        [.run, .walk, .cycle].contains(type)
    }

    /// The four a Watch screen has room for.
    public static func short(for type: CardioType, unit: DistanceUnitPreference) -> [CardioGoalPreset] {
        let wanted: [Double]
        switch type {
        case .cycle: wanted = unit == .miles ? [5, 10, 20, 50] : [10, 20, 40, 100]
        case .run: wanted = [5_000, 10_000, 21_097.5, 42_195].map { $0 / DistanceFormat.unitMeters(unit) }
        default: wanted = unit == .miles ? [1, 2, 3, 5] : [1, 2, 3, 5]
        }
        let presets = all(for: type, unit: unit)
        return wanted.compactMap { value in
            presets.first { abs($0.meters - value * DistanceFormat.unitMeters(unit)) < 1 }
        }
    }

    public static func all(for type: CardioType, unit: DistanceUnitPreference) -> [CardioGoalPreset] {
        let bundle = FeatureLocalization.bundle
        let unitMeters = DistanceFormat.unitMeters(unit)
        func whole(_ count: Int) -> CardioGoalPreset {
            CardioGoalPreset(title: "\(count) \(unit.abbreviation)", meters: Double(count) * unitMeters)
        }
        if type == .cycle {
            return (unit == .miles ? [5, 10, 15, 20, 25, 50, 75, 100] : [10, 20, 30, 40, 60, 80, 100, 160]).map(whole)
        }
        let fiveAndTen = [CardioGoalPreset(title: String(localized: "5K", bundle: bundle), meters: 5_000),
                          CardioGoalPreset(title: String(localized: "10K", bundle: bundle), meters: 10_000)]
        let races = [CardioGoalPreset(title: String(localized: "Half marathon", bundle: bundle), meters: 21_097.5),
                     CardioGoalPreset(title: String(localized: "Marathon", bundle: bundle), meters: 42_195)]
        let others = type == .run
            ? (unit == .miles ? [1, 2, 5, 10, 20] : [1, 3, 15, 30]).map(whole)
            : (unit == .miles ? [1, 2, 3, 5] : [1, 2, 3, 8]).map(whole)
        return (others + fiveAndTen + (type == .run ? races : [])).sorted { $0.meters < $1.meters }
    }

    /// The name of a goal, preset or custom.
    public static func title(meters: Double, type: CardioType, unit: DistanceUnitPreference) -> String {
        all(for: type, unit: unit).first { abs($0.meters - meters) < 1 }?.title
            ?? DistanceFormat.distance(meters, unit: unit)
    }
}
