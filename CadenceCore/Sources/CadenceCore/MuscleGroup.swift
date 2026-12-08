import Foundation

/// The canonical training dimension: free-exercise-db++'s evidence-audited
/// 20-muscle ontology. Raw values are DB++'s strings verbatim, so an annotation
/// reads straight into this type with no translation table, and
/// `TrainingEngineDatabaseTests` fails if a data refresh ever moves the two apart.
///
/// This replaces BOTH the 8-case `BodyPart` and the 21-entry `MuscleCatalog`
/// (DB++ adoption, 2026-08-23, decision D2). The old fine catalog claimed a
/// resolution the data never had: `upper-chest`, `front-delts`, `rear-delts`,
/// `obliques` and `rhomboids` were reachable only from 19 hand-written entries out
/// of ~1000 seeded exercises, so they showed as permanent deficits nobody could
/// close. Every group here has real exercises behind it.
public enum MuscleGroup: String, CaseIterable, Codable, Sendable, Identifiable, Hashable {
    case abdominals
    case abductors
    case adductors
    case biceps
    case calves
    case chest
    case forearms
    case glutes
    case hamstrings
    case lats
    case lowerBack = "lower_back"
    case middleBack = "middle_back"
    case neck
    case quadriceps
    case shoulders
    case traps
    case triceps
    case tibialis
    case rotatorCuff = "rotator_cuff"
    case hipFlexors = "hip_flexors"

    public var id: String { rawValue }

    // MARK: Descriptors

    public var displayName: String {
        switch self {
        case .abdominals: {
            #if os(Linux)
            "Abs"
            #else
            String(localized: "Abs", bundle: .module)
            #endif
        }()
        case .abductors: {
            #if os(Linux)
            "Abductors"
            #else
            String(localized: "Abductors", bundle: .module)
            #endif
        }()
        case .adductors: {
            #if os(Linux)
            "Adductors"
            #else
            String(localized: "Adductors", bundle: .module)
            #endif
        }()
        case .biceps: {
            #if os(Linux)
            "Biceps"
            #else
            String(localized: "Biceps", bundle: .module)
            #endif
        }()
        case .calves: {
            #if os(Linux)
            "Calves"
            #else
            String(localized: "Calves", bundle: .module)
            #endif
        }()
        case .chest: {
            #if os(Linux)
            "Chest"
            #else
            String(localized: "Chest", bundle: .module)
            #endif
        }()
        case .forearms: {
            #if os(Linux)
            "Forearms"
            #else
            String(localized: "Forearms", bundle: .module)
            #endif
        }()
        case .glutes: {
            #if os(Linux)
            "Glutes"
            #else
            String(localized: "Glutes", bundle: .module)
            #endif
        }()
        case .hamstrings: {
            #if os(Linux)
            "Hamstrings"
            #else
            String(localized: "Hamstrings", bundle: .module)
            #endif
        }()
        case .lats: {
            #if os(Linux)
            "Lats"
            #else
            String(localized: "Lats", bundle: .module)
            #endif
        }()
        case .lowerBack: {
            #if os(Linux)
            "Lower Back"
            #else
            String(localized: "Lower Back", bundle: .module)
            #endif
        }()
        case .middleBack: {
            #if os(Linux)
            "Mid Back"
            #else
            String(localized: "Mid Back", bundle: .module)
            #endif
        }()
        case .neck: {
            #if os(Linux)
            "Neck"
            #else
            String(localized: "Neck", bundle: .module)
            #endif
        }()
        case .quadriceps: {
            #if os(Linux)
            "Quads"
            #else
            String(localized: "Quads", bundle: .module)
            #endif
        }()
        case .shoulders: {
            #if os(Linux)
            "Shoulders"
            #else
            String(localized: "Shoulders", bundle: .module)
            #endif
        }()
        case .traps: {
            #if os(Linux)
            "Traps"
            #else
            String(localized: "Traps", bundle: .module)
            #endif
        }()
        case .triceps: {
            #if os(Linux)
            "Triceps"
            #else
            String(localized: "Triceps", bundle: .module)
            #endif
        }()
        case .tibialis: {
            #if os(Linux)
            "Tibialis"
            #else
            String(localized: "Tibialis", bundle: .module)
            #endif
        }()
        case .rotatorCuff: {
            #if os(Linux)
            "Rotator Cuff"
            #else
            String(localized: "Rotator Cuff", bundle: .module)
            #endif
        }()
        case .hipFlexors: {
            #if os(Linux)
            "Hip Flexors"
            #else
            String(localized: "Hip Flexors", bundle: .module)
            #endif
        }()
        }
    }

    public var scientificName: String {
        switch self {
        case .abdominals: {
            #if os(Linux)
            "Rectus Abdominis"
            #else
            String(localized: "Rectus Abdominis", bundle: .module)
            #endif
        }()
        case .abductors: {
            #if os(Linux)
            "Hip Abductors"
            #else
            String(localized: "Hip Abductors", bundle: .module)
            #endif
        }()
        case .adductors: {
            #if os(Linux)
            "Hip Adductors"
            #else
            String(localized: "Hip Adductors", bundle: .module)
            #endif
        }()
        case .biceps: {
            #if os(Linux)
            "Biceps Brachii"
            #else
            String(localized: "Biceps Brachii", bundle: .module)
            #endif
        }()
        case .calves: {
            #if os(Linux)
            "Triceps Surae"
            #else
            String(localized: "Triceps Surae", bundle: .module)
            #endif
        }()
        case .chest: {
            #if os(Linux)
            "Pectoralis Major"
            #else
            String(localized: "Pectoralis Major", bundle: .module)
            #endif
        }()
        case .forearms: {
            #if os(Linux)
            "Forearm Flexors and Extensors"
            #else
            String(localized: "Forearm Flexors and Extensors", bundle: .module)
            #endif
        }()
        case .glutes: {
            #if os(Linux)
            "Gluteus Maximus"
            #else
            String(localized: "Gluteus Maximus", bundle: .module)
            #endif
        }()
        case .hamstrings: {
            #if os(Linux)
            "Hamstrings"
            #else
            String(localized: "Hamstrings", bundle: .module)
            #endif
        }()
        case .lats: {
            #if os(Linux)
            "Latissimus Dorsi"
            #else
            String(localized: "Latissimus Dorsi", bundle: .module)
            #endif
        }()
        case .lowerBack: {
            #if os(Linux)
            "Erector Spinae"
            #else
            String(localized: "Erector Spinae", bundle: .module)
            #endif
        }()
        case .middleBack: {
            #if os(Linux)
            "Rhomboids and Middle Trapezius"
            #else
            String(localized: "Rhomboids and Middle Trapezius", bundle: .module)
            #endif
        }()
        case .neck: {
            #if os(Linux)
            "Cervical Flexors and Extensors"
            #else
            String(localized: "Cervical Flexors and Extensors", bundle: .module)
            #endif
        }()
        case .quadriceps: {
            #if os(Linux)
            "Quadriceps"
            #else
            String(localized: "Quadriceps", bundle: .module)
            #endif
        }()
        case .shoulders: {
            #if os(Linux)
            "Deltoid"
            #else
            String(localized: "Deltoid", bundle: .module)
            #endif
        }()
        case .traps: {
            #if os(Linux)
            "Trapezius"
            #else
            String(localized: "Trapezius", bundle: .module)
            #endif
        }()
        case .triceps: {
            #if os(Linux)
            "Triceps Brachii"
            #else
            String(localized: "Triceps Brachii", bundle: .module)
            #endif
        }()
        case .tibialis: {
            #if os(Linux)
            "Tibialis Anterior"
            #else
            String(localized: "Tibialis Anterior", bundle: .module)
            #endif
        }()
        case .rotatorCuff: {
            #if os(Linux)
            "Rotator Cuff"
            #else
            String(localized: "Rotator Cuff", bundle: .module)
            #endif
        }()
        case .hipFlexors: {
            #if os(Linux)
            "Iliopsoas"
            #else
            String(localized: "Iliopsoas", bundle: .module)
            #endif
        }()
        }
    }

    /// Colloquial search terms. These deliberately absorb the retired fine-grained
    /// names (`obliques`, `upper chest`, `front delts`, `rear delts`, `rhomboids`)
    /// so a user searching for them still finds the right movements.
    public var synonyms: [String] {
        switch self {
        case .abdominals: ["abs", "core", "six pack", "obliques", "stomach"]
        case .abductors: ["abductors", "outer thigh", "glute medius"]
        case .adductors: ["adductors", "inner thigh", "groin"]
        case .biceps: ["bis", "bicep", "biceps"]
        case .calves: ["calves", "calf", "gastroc", "soleus"]
        case .chest: ["pecs", "pec", "chest", "upper chest"]
        case .forearms: ["forearms", "grip", "wrists"]
        case .glutes: ["glutes", "glute", "butt", "hips"]
        case .hamstrings: ["hams", "hamstring", "posterior chain"]
        case .lats: ["lats", "lat", "wings"]
        case .lowerBack: ["lower back", "erectors", "spinal erectors"]
        case .middleBack: ["mid back", "middle back", "rhomboids", "upper back"]
        case .neck: ["neck"]
        case .quadriceps: ["quads", "quad", "thighs"]
        case .shoulders: ["delts", "delt", "shoulders", "front delts", "rear delts", "side delts"]
        case .traps: ["traps", "trap"]
        case .triceps: ["tris", "tricep", "triceps"]
        case .tibialis: ["tibialis", "shins", "shin"]
        case .rotatorCuff: ["rotator cuff", "cuff", "external rotators"]
        case .hipFlexors: ["hip flexors", "psoas", "iliopsoas"]
        }
    }

    /// Broad body region. A grouping and ordering aid for pickers and section
    /// headers ONLY — never a volume dimension. Collapsing volume onto regions is
    /// exactly the simplification this type exists to remove.
    public var region: BodyRegion {
        switch self {
        case .chest: .chest
        case .lats, .middleBack, .lowerBack, .traps, .neck: .back
        case .shoulders, .rotatorCuff: .shoulders
        case .biceps, .triceps, .forearms: .arms
        case .abdominals: .core
        case .glutes: .glutes
        case .quadriceps, .hamstrings, .calves, .adductors, .abductors, .hipFlexors, .tibialis: .legs
        }
    }

    /// All lowercased search tokens for this group.
    public var searchTerms: [String] {
        var seen = Set<String>()
        var out: [String] = []
        for term in [rawValue.replacingOccurrences(of: "_", with: " "), displayName,
                     scientificName, region.rawValue] + synonyms {
            let normalized = term.lowercased()
            if seen.insert(normalized).inserted { out.append(normalized) }
        }
        return out
    }

    // MARK: Ordering

    /// Strict descending average-muscle-mass order, used only to break equal weekly
    /// deficits deterministically. An anatomical planning heuristic for the average
    /// adult, not a claim about any individual's body.
    public static let descendingMassOrder: [MuscleGroup] = [
        .glutes, .quadriceps, .lats, .chest, .hamstrings, .traps, .shoulders,
        .middleBack, .lowerBack, .calves, .adductors, .triceps, .abdominals,
        .biceps, .forearms, .abductors, .hipFlexors, .neck, .rotatorCuff, .tibialis
    ]

    private static let massPriorityByGroup: [MuscleGroup: Int] = Dictionary(
        uniqueKeysWithValues: descendingMassOrder.enumerated().map { ($0.element, $0.offset) }
    )

    /// Lower values are larger muscles. An unknown group deliberately sorts last.
    public static func massPriority(for group: MuscleGroup) -> Int {
        massPriorityByGroup[group] ?? Int.max
    }

    // MARK: Coverage

    /// Every group in the DB++ ontology is tracked and visible by default.
    /// Users can still customize coaching targets in schedule preferences.
    public static let defaultTracked = Set(allCases)

    /// The groups that carry a weekly *target*. The four specialised groups
    /// (neck, tibialis, rotator cuff, hip flexors) remain visible whenever they
    /// have work, but they do not create a permanent 12-set deficit. This is the
    /// 16-group universe the coach planner already documents.
    public static let defaultTargeted = defaultTracked.subtracting([
        .neck, .tibialis, .rotatorCuff, .hipFlexors
    ])

    public var isTrackedByDefault: Bool { Self.defaultTracked.contains(self) }

    /// True when this group contributes to the weekly coverage target.
    public var isTargetedByDefault: Bool { Self.defaultTargeted.contains(self) }

    /// Deterministic display order: tracked groups first in `descendingMassOrder`,
    /// then the rest in the same order. Callers that want an alphabetical list sort
    /// `displayName` themselves.
    public static let canonicalOrder: [MuscleGroup] =
        descendingMassOrder.filter { defaultTracked.contains($0) }
        + descendingMassOrder.filter { !defaultTracked.contains($0) }

    private static let canonicalIndexByGroup: [MuscleGroup: Int] = Dictionary(
        uniqueKeysWithValues: canonicalOrder.enumerated().map { ($0.element, $0.offset) }
    )

    /// Position in `canonicalOrder` — the tie-break every list, deficit sort and
    /// diagnostic ordering uses, so two surfaces can never disagree about order.
    public static func canonicalIndex(_ group: MuscleGroup) -> Int {
        canonicalIndexByGroup[group] ?? Int.max
    }

    /// Groups sorted into `canonicalOrder`.
    public static func sorted(_ groups: some Sequence<MuscleGroup>) -> [MuscleGroup] {
        groups.sorted { canonicalIndex($0) < canonicalIndex($1) }
    }

    /// The lower body, for the optimizer's upper/lower split classification.
    /// `abdominals` is deliberately absent: core work is treated as neutral.
    public static let lowerBody: Set<MuscleGroup> = [
        .quadriceps, .hamstrings, .glutes, .calves, .adductors, .abductors,
        .hipFlexors, .tibialis
    ]

    // MARK: Canonicalization

    /// Every string that resolves to a group: DB++ raw values, the retired
    /// `MuscleCatalog` ids, and upstream free-exercise-db spellings.
    private static let aliases: [String: MuscleGroup] = {
        var table: [String: MuscleGroup] = [:]
        for group in allCases { table[group.rawValue] = group }
        // Retired MuscleCatalog ids. The fine-grained ones fold into the group the
        // evidence can actually distinguish (decision D7).
        table["abs"] = .abdominals
        table["obliques"] = .abdominals
        table["quads"] = .quadriceps
        table["delts"] = .shoulders
        table["front_delts"] = .shoulders
        table["rear_delts"] = .shoulders
        table["side_delts"] = .shoulders
        table["rhomboids"] = .middleBack
        table["upper_chest"] = .chest
        // Upstream spellings normalise into raw values via the underscore
        // substitution in `canonical(_:)`, so "lower back" and "middle back" are
        // already covered. `neck` maps to itself: the pre-DB++ import mapped it onto
        // traps, which this replaces.
        return table
    }()

    /// Resolves any historical, upstream, or user-typed muscle string to a group.
    /// Returns `nil` for genuinely unknown input rather than guessing.
    public static func canonical(_ value: String) -> MuscleGroup? {
        let normalized = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
        guard !normalized.isEmpty else { return nil }
        return aliases[normalized]
    }

    /// Canonicalizes a list, preserving order and dropping duplicates and unknowns.
    public static func canonicalize(_ values: [String]) -> [MuscleGroup] {
        var seen = Set<MuscleGroup>()
        var out: [MuscleGroup] = []
        for value in values {
            if let group = canonical(value), seen.insert(group).inserted { out.append(group) }
        }
        return out
    }

    /// Default groups for an exercise category, used when creating a custom
    /// exercise with no template to copy facets from.
    public static func defaults(forCategory category: ExerciseCategory) -> [MuscleGroup] {
        switch category {
        case .push: [.chest, .shoulders, .triceps]
        case .pull: [.lats, .biceps]
        case .legs: [.quadriceps, .hamstrings, .glutes]
        case .core: [.abdominals]
        case .cardio, .plyometrics, .other: []
        }
    }
}
