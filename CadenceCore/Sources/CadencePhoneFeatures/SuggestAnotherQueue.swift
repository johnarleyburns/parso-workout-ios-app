import CadenceCore
import Foundation

/// Which suggestion "Suggest another" shows next while the athlete browses
/// exercise details. Never repeats one already shown in this visit.
public struct SuggestAnotherQueue: Equatable, Sendable {
    public private(set) var shownIDs: Set<String> = []

    public init() {}

    public mutating func markShown(_ id: String) { shownIDs.insert(id) }

    /// Takes the next unseen idea out of `ideas`, or nil when more are needed.
    public mutating func next(from ideas: inout [SuggestedWorkoutExercise]) -> SuggestedWorkoutExercise? {
        guard let index = ideas.firstIndex(where: { !shownIDs.contains($0.candidateID) }) else { return nil }
        let idea = ideas.remove(at: index)
        shownIDs.insert(idea.candidateID)
        return idea
    }

    /// Ideas still waiting to be shown.
    public func remaining(in ideas: [SuggestedWorkoutExercise]) -> Int {
        ideas.reduce(0) { $0 + (shownIDs.contains($1.candidateID) ? 0 : 1) }
    }
}
