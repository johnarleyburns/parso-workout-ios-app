import Foundation

/// The top-level workout types offered by the Start Workout picker
/// (field-testing §02, decision #9). Each routes to a purpose-built screen.
/// Distinct from `CardioType`/`ExerciseCategory`: this is the entry-point
/// taxonomy the user chooses from first.
public enum WorkoutType: String, CaseIterable, Codable, Sendable, Identifiable {
    case weights
    case run
    case walk
    case cycle
    case rowing
    case swim
    case elliptical
    case stairClimber
    case dance
    case hiit
    case boxing
    case other

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .weights: return coreText("Strength")
        case .run: return coreText("Run")
        case .walk: return coreText("Walk")
        case .cycle: return coreText("Cycle")
        case .rowing: return coreText("Rowing")
        case .swim: return coreText("Swim")
        case .elliptical: return coreText("Elliptical")
        case .stairClimber: return coreText("Stairs")
        case .dance: return coreText("Dance")
        case .hiit: return "HIIT"
        case .boxing: return coreText("Boxing")
        case .other: return coreText("Custom")
        }
    }

    public var symbol: String {
        switch self {
        case .weights: return "dumbbell"
        case .run: return "figure.run"
        case .walk: return "figure.walk"
        case .cycle: return "figure.outdoor.cycle"
        case .rowing: return "figure.rower"
        case .swim: return "figure.pool.swim"
        case .elliptical: return "figure.elliptical"
        case .stairClimber: return "figure.stairs"
        case .dance: return "figure.dance"
        case .hiit: return "figure.highintensity.intervaltraining"
        case .boxing: return "figure.boxing"
        case .other: return "figure.mixed.cardio"
        }
    }

    /// Outdoor types that record a GPS route (field-testing §05).
    public var usesGPS: Bool {
        switch self {
        case .run, .walk, .cycle, .rowing: return true
        default: return false
        }
    }

    /// True for movements logged as a strength session (sets/reps/weight),
    /// false for the cardio/interval recorder.
    public var isStrength: Bool { self == .weights }

    /// Cardio types offered as their own launcher row or picker entry. HIIT is
    /// deliberately absent: interval training is a mode under every cardio
    /// type, not a top-level workout. Other Cardio is presented separately
    /// because it asks for a description first.
    public static var selectableCardio: [WorkoutType] {
        allCases.filter { $0 != .weights && $0 != .hiit && $0 != .other }
    }

    public init?(cardioType: CardioType) {
        switch cardioType {
        case .run: self = .run
        case .walk: self = .walk
        case .cycle: self = .cycle
        case .rowing: self = .rowing
        case .swim: self = .swim
        case .elliptical: self = .elliptical
        case .stairClimber: self = .stairClimber
        case .dance: self = .dance
        case .hiit: self = .hiit
        case .boxing: self = .boxing
        case .other: self = .other
        }
    }

    /// Maps a cardio/interval `WorkoutType` to its `CardioType`. Returns nil for
    /// `.weights`, which is logged as a strength session, not cardio.
    public var cardioType: CardioType? {
        switch self {
        case .weights: return nil
        case .run: return .run
        case .walk: return .walk
        case .cycle: return .cycle
        case .rowing: return .rowing
        case .swim: return .swim
        case .elliptical: return .elliptical
        case .stairClimber: return .stairClimber
        case .dance: return .dance
        case .hiit: return .hiit
        case .boxing: return .boxing
        case .other: return .other
        }
    }
}
