import Foundation
import CadenceCore

/// Pure search rules for Find's routine library. The view supplies the loaded
/// groups and saved names; the filtering stays headlessly testable.
public enum RoutineBrowserFilter {
    /// Keeps a group only when at least one of its plans matches. A group that
    /// matches by exercise name still carries its original evidence citations.
    public static func groups(_ groups: [WorkoutRoutineGroup],
                              matching query: String) -> [WorkoutRoutineGroup] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return groups }
        return groups.compactMap { group in
            let plans = group.plans.filter { plan in
                matches(name: plan.name,
                        exerciseNames: plan.movementNames,
                        query: needle)
            }
            guard !plans.isEmpty else { return nil }
            return WorkoutRoutineGroup(info: group.info, plans: plans)
        }
    }

    public static func names(_ names: [String], matching query: String) -> [String] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return names }
        return names.filter { $0.localizedCaseInsensitiveContains(needle) }
    }

    public static func matches(name: String, exerciseNames: [String], query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }
        if name.localizedCaseInsensitiveContains(needle) { return true }
        return exerciseNames.contains { $0.localizedCaseInsensitiveContains(needle) }
    }
}
