import Foundation

/// One approved 2D photo bundled with the yoga catalog.
public struct YogaMedia: Sendable, Hashable {
    public let mediaID: String
    public let file: String
    public let author: String
    public let license: String
    public let licenseURL: String
    public let filePageURL: String
    public let attribution: String
    /// Owner-supplied JPEG for a custom pose. Bundled catalog media leave this
    /// nil and resolve `file` through the app's photo bundle.
    public let data: Data?

    public init(
        mediaID: String,
        file: String,
        author: String,
        license: String,
        licenseURL: String,
        filePageURL: String,
        attribution: String,
        data: Data? = nil
    ) {
        self.mediaID = mediaID
        self.file = file
        self.author = author
        self.license = license
        self.licenseURL = licenseURL
        self.filePageURL = filePageURL
        self.attribution = attribution
        self.data = data
    }
}

/// Localized copy for one pose. The loader stores English plus every locale
/// the database actually carries; lookup falls back `locale -> base -> en`.
public struct YogaPoseText: Sendable, Hashable {
    public let name: String
    public let aliases: [String]
    public let instructions: String
    public let cues: [String]
    public let modifications: [String]
    public let avoidIf: [String]
    public let breathCue: String

    public init(
        name: String,
        aliases: [String],
        instructions: String,
        cues: [String],
        modifications: [String],
        avoidIf: [String],
        breathCue: String
    ) {
        self.name = name
        self.aliases = aliases
        self.instructions = instructions
        self.cues = cues
        self.modifications = modifications
        self.avoidIf = avoidIf
        self.breathCue = breathCue
    }
}

public struct YogaPose: Sendable, Identifiable, Hashable {
    public let id: String
    public let englishName: String
    public let sanskritName: String
    public let category: String
    public let defaultHoldSeconds: Int
    public let media: YogaMedia?
    public let text: [String: YogaPoseText]
    public let locales: [String]

    public init(
        id: String,
        englishName: String,
        sanskritName: String,
        category: String,
        defaultHoldSeconds: Int,
        media: YogaMedia?,
        text: [String: YogaPoseText],
        locales: [String]
    ) {
        self.id = id
        self.englishName = englishName
        self.sanskritName = sanskritName
        self.category = category
        self.defaultHoldSeconds = defaultHoldSeconds
        self.media = media
        self.text = text
        self.locales = locales
    }

    public func text(for locale: String?) -> YogaPoseText {
        let resolved = YogaLocale.resolve(locale, available: Set(text.keys))
        return text[resolved] ?? text["en"] ?? YogaPoseText(
            name: englishName,
            aliases: [],
            instructions: "",
            cues: [],
            modifications: [],
            avoidIf: [],
            breathCue: ""
        )
    }
}

public struct YogaRoutineStep: Sendable, Hashable {
    public let poseID: String
    public let holdSeconds: Int
    public let side: String
    public let cue: String
    public let section: String
    public let roundIndex: Int

    public init(
        poseID: String,
        holdSeconds: Int,
        side: String,
        cue: String,
        section: String,
        roundIndex: Int
    ) {
        self.poseID = poseID
        self.holdSeconds = holdSeconds
        self.side = side
        self.cue = cue
        self.section = section
        self.roundIndex = roundIndex
    }
}

public struct YogaRoutineProvenance: Sendable, Hashable {
    public let source: String
    public let license: String
    public let changes: String
    public let sourceRefs: [String]
    public let isExactPublishedSequence: Bool

    public init(
        source: String,
        license: String,
        changes: String,
        sourceRefs: [String],
        isExactPublishedSequence: Bool
    ) {
        self.source = source
        self.license = license
        self.changes = changes
        self.sourceRefs = sourceRefs
        self.isExactPublishedSequence = isExactPublishedSequence
    }
}

public struct YogaEvidenceReference: Sendable, Identifiable, Hashable {
    public let id: String
    public let title: String
    public let authors: String
    public let year: Int
    public let type: String
    public let url: String
    public let journal: String

    public init(
        id: String,
        title: String,
        authors: String,
        year: Int,
        type: String,
        url: String,
        journal: String
    ) {
        self.id = id
        self.title = title
        self.authors = authors
        self.year = year
        self.type = type
        self.url = url
        self.journal = journal
    }
}

public struct YogaRoutine: Sendable, Identifiable, Hashable {
    public let id: String
    public let minutes: Int
    public let level: String
    public let intent: [String]
    public let steps: [YogaRoutineStep]
    public let provenance: YogaRoutineProvenance
    public let evidenceLevel: String
    public let evidenceNote: String
    public let science: [YogaEvidenceReference]
    public let safety: [YogaEvidenceReference]
    public let titles: [String: String]
    public let summaries: [String: String]
    /// Routine-specific practitioner photograph. Built-in catalog routines
    /// carry a photo of the style being practiced rather than borrowing one
    /// arbitrary pose's photo.
    public let media: YogaMedia?

    public init(
        id: String,
        minutes: Int,
        level: String,
        intent: [String],
        steps: [YogaRoutineStep],
        provenance: YogaRoutineProvenance,
        evidenceLevel: String,
        evidenceNote: String,
        science: [YogaEvidenceReference],
        safety: [YogaEvidenceReference],
        titles: [String: String],
        summaries: [String: String],
        media: YogaMedia? = nil
    ) {
        self.id = id
        self.minutes = minutes
        self.level = level
        self.intent = intent
        self.steps = steps
        self.provenance = provenance
        self.evidenceLevel = evidenceLevel
        self.evidenceNote = evidenceNote
        self.science = science
        self.safety = safety
        self.titles = titles
        self.summaries = summaries
        self.media = media
    }

    public func title(for locale: String?) -> String {
        let resolved = YogaLocale.resolve(locale, available: Set(titles.keys))
        return titles[resolved] ?? titles["en"] ?? id
    }

    public func summary(for locale: String?) -> String {
        let resolved = YogaLocale.resolve(locale, available: Set(summaries.keys))
        return summaries[resolved] ?? summaries["en"] ?? ""
    }

    public var totalHoldSeconds: Int {
        steps.reduce(0) { $0 + $1.holdSeconds }
    }
}

public struct YogaCatalog: Sendable {
    public let poses: [String: YogaPose]
    public let routines: [YogaRoutine]
    public let locales: [String]
    public let defaultLocale: String
    public let schemaVersion: String
    public let releaseStatus: String

    public init(
        poses: [String: YogaPose],
        routines: [YogaRoutine],
        locales: [String],
        defaultLocale: String,
        schemaVersion: String,
        releaseStatus: String
    ) {
        self.poses = poses
        self.routines = routines
        self.locales = locales
        self.defaultLocale = defaultLocale
        self.schemaVersion = schemaVersion
        self.releaseStatus = releaseStatus
    }

    public func pose(_ id: String) -> YogaPose? { poses[id] }

    public func routine(_ id: String) -> YogaRoutine? {
        routines.first { $0.id == id }
    }

    /// Adds owner-authored poses without changing the bundled routines. This is
    /// a value-level merge so the cached fydb++ catalog is never mutated.
    public func adding(customPoses: [YogaPose]) -> YogaCatalog {
        guard !customPoses.isEmpty else { return self }
        var merged = poses
        for pose in customPoses where merged[pose.id] == nil {
            merged[pose.id] = pose
        }
        return YogaCatalog(poses: merged, routines: routines, locales: locales,
                           defaultLocale: defaultLocale, schemaVersion: schemaVersion,
                           releaseStatus: releaseStatus)
    }
}

public enum YogaCatalogError: Error, LocalizedError {
    case missingBundledDatabase
    case invalidDatabase(String)

    public var errorDescription: String? {
        switch self {
        case .missingBundledDatabase:
            return "The bundled Free Yoga DB++ database is missing."
        case .invalidDatabase(let detail):
            return "The Free Yoga DB++ database could not be read: \(detail)"
        }
    }
}

public enum YogaLevelLabel {
    /// fydb++ stores stable English level keys. Render the app-localized label
    /// without changing the catalog value used for filtering and persistence.
    public static func localized(_ level: String) -> String {
        switch level.lowercased() {
        case "beginner":
            #if os(Linux)
            return "Beginner"
            #else
            return String(localized: "Beginner", bundle: .module)
            #endif
        case "intermediate":
            #if os(Linux)
            return "Intermediate"
            #else
            return String(localized: "Intermediate", bundle: .module)
            #endif
        case "advanced":
            #if os(Linux)
            return "Advanced"
            #else
            return String(localized: "Advanced", bundle: .module)
            #endif
        case "custom":
            #if os(Linux)
            return "Custom"
            #else
            return String(localized: "Custom", bundle: .module)
            #endif
        default:
            return level.capitalized
        }
    }
}

public enum YogaLocale {
    /// Resolve `requested -> base language -> en` against the locales the
    /// catalog actually carries. Handles `en-GB`, `pt-BR`, and `zh-Hans-CN`.
    public static func resolve(_ requested: String?, available: Set<String>) -> String {
        guard let requested, !requested.isEmpty else { return "en" }
        let normalized = requested.replacingOccurrences(of: "_", with: "-")
        if available.contains(normalized) { return normalized }
        let parts = normalized.split(separator: "-")
        if parts.count >= 2 {
            let two = parts.prefix(2).joined(separator: "-")
            if available.contains(two) { return two }
        }
        if parts.first == "zh" {
            // iOS often names Chinese by region alone ("zh_CN", "zh_TW").
            let traditional = parts.contains { ["Hant", "TW", "HK", "MO"].contains($0) }
            let script = traditional ? "zh-Hant" : "zh-Hans"
            if available.contains(script) { return script }
        }
        if let base = parts.first {
            let code = String(base)
            if available.contains(code) { return code }
        }
        return "en"
    }
}
