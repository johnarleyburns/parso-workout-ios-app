import Foundation

/// Why the live-workout Add Exercise surface is open.
///
/// The phone now offers two distinct entry points and the Watch mirrors them:
/// Find is searchable; Coach's Exercise shows only the ranked next movement and
/// a redo action. Both can add the result, but neither is the workout plan.
public enum WatchAddExerciseMode: String, CaseIterable, Identifiable, Sendable {
    case find
    case coach

    public var id: String { rawValue }

    public var pageTitle: String {
        switch self {
        case .find: "Find Exercise"
        case .coach: "Coach's Exercise"
        }
    }

    public var showsSearch: Bool {
        switch self {
        case .find: true
        case .coach: false
        }
    }

    public var showsSuggestAnother: Bool {
        switch self {
        case .find: false
        case .coach: true
        }
    }

    public var showsCustomExercise: Bool {
        switch self {
        case .find: true
        case .coach: false
        }
    }
}
