import Foundation

// Round 4 Part B — a concrete "prescribed work" model (round4b-plan.md §core).
// Pure value types: the built-in strength-preset catalog is built from the
// evidence-annotated routine library shipped by free-exercise-db++ (v1.21+).
// A launched `WorkoutSession` remembers its plan via an additive `planKey` and
// resolves it here, so there is no SwiftData schema for plans and nothing to
// migrate.

/// Where a plan came from. `.user` remains reserved for the future custom-plan
/// store; generated coach suggestions use their own non-persisted source.
public enum PlanSource: String, Codable, Sendable {
    case strengthPreset, coachSuggested, user
}

/// The prescribed scheme — how the work is structured + timed. Strength is the
/// only scheme (presets + custom builder, B-2): items carry target sets/reps.
public enum WorkoutScheme: Equatable, Hashable, Sendable, Codable {
    case strength
}

/// One prescribed movement within a plan.
public struct PlanItem: Equatable, Hashable, Sendable, Codable, Identifiable {
    public let id: Int
    public let movement: String
    public let reps: Int?
    public let distanceM: Double?
    public let loadLb: Double?
    public let loadLbFemale: Double?
    public let targetSets: Int?
    public let note: String?
    public let loadPercentage: Double?

    public init(id: Int, movement: String, reps: Int? = nil, distanceM: Double? = nil,
                loadLb: Double? = nil, loadLbFemale: Double? = nil,
                targetSets: Int? = nil, note: String? = nil,
                loadPercentage: Double? = nil) {
        self.id = id
        self.movement = movement
        self.reps = reps
        self.distanceM = distanceM
        self.loadLb = loadLb
        self.loadLbFemale = loadLbFemale
        self.targetSets = targetSets
        self.note = note
        self.loadPercentage = loadPercentage
    }
}

/// A concrete, prescribed workout (a strength preset or a user's custom build).
public struct WorkoutPlan: Equatable, Hashable, Sendable, Identifiable, Codable {
    public let id: String         // stable key: "preset-5x5-1a"
    public let name: String
    public let source: PlanSource
    public let scheme: WorkoutScheme
    public let items: [PlanItem]
    public let notes: String?
    /// A "template" strength preset (Push/Pull/Legs, calisthenics …) whose
    /// set/rep scheme is chosen at launch via the rep-scheme chooser and applied
    /// to every movement (feedback batch 3). Fixed programs (5×5, Olympic days)
    /// carry their own scheme and leave this false.
    public let flexibleScheme: Bool
    /// A workout-wide ladder saved by the custom routine builder. Optional and
    /// additive: older plans and JSON backups decode as `nil`, which preserves
    /// their previous per-item prescription behavior.
    public let repLadder: [Int]?

    public init(id: String, name: String, source: PlanSource,
                scheme: WorkoutScheme, items: [PlanItem], notes: String? = nil,
                flexibleScheme: Bool = false, repLadder: [Int]? = nil) {
        self.id = id
        self.name = name
        self.source = source
        self.scheme = scheme
        self.items = items
        self.notes = notes
        self.flexibleScheme = flexibleScheme
        self.repLadder = repLadder
    }

    /// Movement names to pre-load into the session (first appearance order,
    /// de-duplicated so a movement used twice isn't double-listed).
    public var movementNames: [String] {
        var seen = Set<String>()
        return items.compactMap { seen.insert($0.movement).inserted ? $0.movement : nil }
    }

    /// Title to stamp on a launched session — strength presets keep their plain
    /// name ("5×5", "Push").
    public var displayTitle: String { name }

    /// A short, human display of the scheme. Strength is the only scheme.
    public var schemeSummary: String {
        switch scheme {
        case .strength: return coreText("Strength")
        }
    }
}

// MARK: - Strength preset library

/// Built-in "Start from Library" strength workouts. The movement lists, sets,
/// reps, percentage loads, and flex/fixed flags all come from the
/// evidence-annotated `RoutineLibrary` in free-exercise-db++ v1.21+. The app
/// keeps only the stable local `WorkoutPlan` value type and a safe fallback.
public enum StrengthPresets {
    /// A flexible fallback used when the bundled routine library cannot load,
    /// so `pickRoutine` never has to force-index an empty array.
    public static let fallback: WorkoutPlan = {
        let movements = ["Back Squat", "Bench Press", "Deadlift"]
        return WorkoutPlan(
            id: "preset-fullbody-fallback", name: "Full Body",
            source: .strengthPreset, scheme: .strength,
            items: movements.enumerated().map { index, movement in
                PlanItem(id: index, movement: movement, reps: 10, targetSets: 3)
            },
            flexibleScheme: true)
    }()

    /// Every reference routine plan, in the order published by DB++.
    public static let all: [WorkoutPlan] = StrengthRoutineLibrary.plans
}

// MARK: - Plan resolution

/// Resolves a `WorkoutSession.planKey` back to its plan in the built-in strength
/// preset catalog. Returns nil for ad-hoc sessions and legacy keys (e.g. a
/// removed CrossFit benchmark), which then render read-only from their stored title.
public enum PlanCatalog {
    public static func plan(forKey key: String) -> WorkoutPlan? {
        StrengthPresets.all.first { $0.id == key }
    }
}

// MARK: - Routine info (science audit 2026-06-19)

/// Presentation view of one evidence-annotated routine. The summary, notes,
/// evidence basis, and citations come from free-exercise-db++'s routine
/// library; the local citation registry only supplies the shared tappable
/// citation objects the UI already renders.
public struct RoutineInfo: Sendable, Identifiable {
    public let id: String
    public let groupName: String
    public let summary: String
    public let notes: String?
    public let evidenceBasis: String?
    public let citations: [Citation]
    /// The training style free-exercise-db++ files the routine under.
    public let category: String?

    public init(id: String, groupName: String, summary: String,
                notes: String? = nil, evidenceBasis: String? = nil,
                citations: [Citation], category: String? = nil) {
        self.category = category
        self.id = id
        self.groupName = groupName
        self.summary = summary
        self.notes = notes
        self.evidenceBasis = evidenceBasis
        self.citations = citations
    }

    public init(routine: DBPPReferenceRoutine) {
        self.id = routine.routineId
        self.category = routine.category
        self.groupName = routine.name
        self.summary = routine.summary
        self.notes = routine.notes
        self.evidenceBasis = routine.evidence.basis
        self.citations = routine.evidence.citations.map { citation in
            CitationRegistry.citation(forId: citation.citationId) ?? Citation(
                id: citation.citationId,
                authors: citation.authors,
                year: citation.year,
                title: citation.title,
                source: citation.source,
                url: citation.url)
        }
    }

    /// The summary the Info sheet renders. DB++'s evidence caveat is appended
    /// inside the same text block so the design ratchet's type scale does not
    /// grow a new text role.
    public var displaySummary: String {
        guard let notes, !notes.isEmpty else { return summary }
        return summary + "\n\n" + notes
    }
}
