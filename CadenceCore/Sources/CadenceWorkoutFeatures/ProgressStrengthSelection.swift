import CadenceFeatures
import Foundation
import CadenceCore

/// The lifts selected in Progress → Strength over time. The default powerlifting
/// view is persisted separately from the chart data so custom lifts can be
/// selected without changing the four canonical series.
public struct ProgressStrengthSelection: Equatable, Sendable {
    public static let persistenceKey = "progress.selectedStrengthLifts.v1"
    public static let defaultNames: Set<String> = [
        "Bench Press", "Back Squat", "Deadlift", "Total"
    ]

    public private(set) var selectedNames: Set<String>

    public init(selectedNames: Set<String> = Self.defaultNames) {
        self.selectedNames = selectedNames
    }

    public static func persisted(defaults: DefaultsStoring = UserDefaults.standard) -> Self {
        guard let data = defaults.data(forKey: persistenceKey),
              let names = try? JSONDecoder().decode([String].self, from: data) else {
            return Self()
        }
        return Self(selectedNames: Set(names.map(migratedName)))
    }

    /// The default-lift menu must show canonical lifts even when the 12-week
    /// window has no sessions for them. Otherwise a user cannot unselect
    /// Deadlift to chart Snatch and Clean & Jerk instead.
    public static func pickerNames(defaults: Set<String>,
                                   available: [String],
                                   empty: [String]) -> [String] {
        var names = available.filter { defaults.contains($0) }
        for name in empty where !names.contains(name) {
            names.append(name)
        }
        return names
    }

    public func persist(defaults: DefaultsStoring = UserDefaults.standard) {
        let names = selectedNames.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        if let data = try? JSONEncoder().encode(names) {
            defaults.set(data, forKey: Self.persistenceKey)
        }
    }

    public mutating func toggle(_ name: String) {
        if selectedNames.contains(name) {
            selectedNames.remove(name)
        } else {
            selectedNames.insert(name)
        }
    }

    private static func migratedName(_ name: String) -> String {
        switch name {
        case "Squat", "Barbell Squat": return "Back Squat"
        case "Combined": return "Total"
        default: return name
        }
    }
}
