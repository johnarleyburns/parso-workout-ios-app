import CadenceFeatures
import Foundation
import CadenceCore

/// The strength launches offered on iPhone, iPad, and Apple Watch.
/// Quick Lift starts a new empty workout immediately; Coach's Lift keeps the
/// personalized suggestion and its reviewable workout plan.
public enum HomeStrengthStartChoice: String, CaseIterable, Identifiable, Sendable {
    case quick
    case suggested
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .quick: "Strength"
        case .suggested: "Coach's Lift"
        }
    }
}

public enum HomeRecentCardioChoices {
    public static let visibleLimit = 3

    public static func recent<T: Hashable>(_ types: [T]) -> [T] {
        var seen = Set<T>()
        return Array(types.filter { seen.insert($0).inserted }.prefix(visibleLimit))
    }
}


/// Shared ordering and destinations for the phone list and Watch launcher.
/// Titles are localized by the presenting app's string catalog.
public enum HomeWorkoutStartChoice: Hashable, Identifiable, Sendable {
    case strength(HomeStrengthStartChoice)
    case cardio(WorkoutType)
    /// A generic indoor cardio recorder that starts immediately, without the
    /// workout-plan or cardio setup screens.
    case quickCardio
    /// Cardio's counterpart to `.strength(.suggested)`: suggests a cardio
    /// session the same way strength suggestions already work, rather than
    /// picking a fixed `WorkoutType`.
    case suggestedCardio

    public static let selectionStorageKey = "home.workoutStartChoice"
    public static let defaultChoice: Self = .strength(.quick)

    /// Persist stable identities rather than localized labels or list positions.
    /// Unknown values fall back safely if a future release removes a choice.
    public static func restored(from identifier: String) -> Self {
        allChoices.first { $0.id == identifier } ?? defaultChoice
    }

    /// The workout list offers Quick Lift only. Coach's Lift stays available
    /// from the dashboard suggestion card, not as a generic list row.
    public static let strengthChoices: [Self] = [.strength(.quick)]
    /// Fixed cardio types first, then the coach's recommendation last. HIIT is
    /// not a top-level choice: it is now an Intervals mode inside every cardio
    /// type. Putting Recommend at the bottom keeps the concrete choices
    /// predictable while still offering the personalized option.
    public static let cardioChoices: [Self] = {
        let fixedTypes = WorkoutType.selectableCardio + [.other]
        return fixedTypes.map { HomeWorkoutStartChoice.cardio($0) }
            + [HomeWorkoutStartChoice.suggestedCardio]
    }()
    public static let allChoices: [Self] = [
        .strength(.quick), .quickCardio
    ] + cardioChoices

    public var id: String {
        switch self {
        case .strength(let source): "strength.\(source.rawValue)"
        case .cardio(let type): "cardio.\(type.rawValue)"
        case .quickCardio: "cardio.quick"
        case .suggestedCardio: "cardio.suggested"
        }
    }

    public var title: String {
        switch self {
        case .strength(let source): source.title
        case .cardio(.other): "Other"
        case .cardio(let type): type.displayName
        case .quickCardio: "Cardio"
        case .suggestedCardio: "Cardio for You"
        }
    }

    public var symbol: String {
        switch self {
        case .strength(.quick): "dumbbell.fill"
        case .strength(.suggested): "sparkles"
        case .cardio(let type): type.symbol
        case .quickCardio: "bolt.heart.fill"
        case .suggestedCardio: "heart.fill"
        }
    }
}
