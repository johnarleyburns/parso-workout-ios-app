import Foundation
import FreeYogaDBPlusPlus

/// Loads the pinned Free Yoga DB++ 0.1.0-preview database into immutable,
/// Sendable value types. The raw `Database` is Foundation-only and keeps
/// `[String: Any]` records, so it is translated once and then discarded.
public enum YogaCatalogLoader {
    public static func loadBundled() throws -> YogaCatalog {
        guard let url = Bundle.module.url(
            forResource: "free-yoga-db-plusplus",
            withExtension: "json"
        ) else {
            throw YogaCatalogError.missingBundledDatabase
        }
        return try load(url: url)
    }

    public static func load(url: URL) throws -> YogaCatalog {
        try load(data: Data(contentsOf: url))
    }

    public static func load(data: Data) throws -> YogaCatalog {
        let database: Database
        do {
            database = try Database.load(data: data)
        } catch {
            throw YogaCatalogError.invalidDatabase(error.localizedDescription)
        }
        return try makeCatalog(from: database)
    }

    static func makeCatalog(from database: Database) throws -> YogaCatalog {
        let locales = database.locales.isEmpty ? ["en"] : database.locales
        var poses: [String: YogaPose] = [:]
        poses.reserveCapacity(database.poses.count)
        for (poseID, pose) in database.poses {
            poses[poseID] = makePose(pose, database: database, locales: locales)
        }

        var routines: [YogaRoutine] = []
        routines.reserveCapacity(database.routines.count)
        for (_, routine) in database.routines {
            routines.append(try makeRoutine(routine, database: database, locales: locales))
        }
        routines.sort {
            if $0.minutes != $1.minutes { return $0.minutes < $1.minutes }
            return $0.title(for: "en") < $1.title(for: "en")
        }

        guard !poses.isEmpty, !routines.isEmpty else {
            throw YogaCatalogError.invalidDatabase("catalog has no poses or routines")
        }

        return YogaCatalog(
            poses: poses,
            routines: routines,
            locales: locales,
            defaultLocale: database.defaultLocale,
            schemaVersion: database.schemaVersion,
            releaseStatus: database.releaseStatus
        )
    }

    private static func makePose(
        _ pose: Pose,
        database: Database,
        locales: [String]
    ) -> YogaPose {
        let source = pose.data.object("source")
        let englishName = source.string("name")
        let englishInstructions = source.string("description")
        let englishCues = source.strings("alignmentCues")
        let englishModifications = source.strings("modifications")
        let englishAvoidIf = source.strings("avoidIf")
        let englishBreathCue = source.string("breathCue")

        let nameEntries = pose.data.object("localizedNames")
        let instructionEntries = pose.data.object("localizedInstructions")
        var text: [String: YogaPoseText] = [:]
        text["en"] = YogaPoseText(
            name: englishName,
            aliases: source.strings("altNames"),
            instructions: englishInstructions,
            cues: englishCues,
            modifications: englishModifications,
            avoidIf: englishAvoidIf,
            breathCue: englishBreathCue
        )
        let carried = Set(nameEntries.keys).union(instructionEntries.keys)
        for locale in carried where locale != "en" {
            let names = nameEntries.object(locale)
            let instructions = instructionEntries.object(locale)
            text[locale] = YogaPoseText(
                name: names.string("preferred").isEmpty ? englishName : names.string("preferred"),
                aliases: names.strings("aliases"),
                instructions: instructions.string("description").isEmpty
                    ? englishInstructions
                    : instructions.string("description"),
                cues: instructions.strings("alignmentCues").isEmpty
                    ? englishCues
                    : instructions.strings("alignmentCues"),
                modifications: instructions.strings("modifications").isEmpty
                    ? englishModifications
                    : instructions.strings("modifications"),
                avoidIf: instructions.strings("avoidIf").isEmpty
                    ? englishAvoidIf
                    : instructions.strings("avoidIf"),
                breathCue: instructions.string("breathCue").isEmpty
                    ? englishBreathCue
                    : instructions.string("breathCue")
            )
        }

        let mediaID = pose.data.object("media").string("primaryMediaId")
        let media = database.media[mediaID] as? [String: Any]
        return YogaPose(
            id: pose.poseId,
            englishName: englishName,
            sanskritName: source.string("sanskrit"),
            category: source.string("category"),
            defaultHoldSeconds: source.intValue("defaultHoldSec") ?? 30,
            media: media.map { makeMedia(mediaID: mediaID, record: $0) },
            text: text,
            locales: locales
        )
    }

    private static func makeMedia(mediaID: String, record: [String: Any]) -> YogaMedia {
        YogaMedia(
            mediaID: mediaID,
            file: record.string("file"),
            author: record.string("author"),
            license: record.string("license"),
            licenseURL: record.string("licenseUrl"),
            filePageURL: record.string("filePageUrl"),
            attribution: record.string("attributionText")
        )
    }

    private static func makeRoutine(
        _ routine: Routine,
        database: Database,
        locales: [String]
    ) throws -> YogaRoutine {
        let expanded: [ExpandedStep]
        do {
            expanded = try routine.expand(in: database)
        } catch {
            throw YogaCatalogError.invalidDatabase(
                "routine \(routine.routineId): \(error.localizedDescription)"
            )
        }
        let steps = expanded.map {
            YogaRoutineStep(
                poseID: $0.pose.poseId,
                holdSeconds: $0.holdSec,
                side: $0.side,
                cue: $0.cue,
                section: $0.section,
                roundIndex: $0.roundIndex
            )
        }
        let provenanceRecord = routine.data.object("provenance")
        let evidenceRecord = routine.data.object("evidence")
        let routineMediaID = routine.data.object("media").string("primaryMediaId")
        let routineMediaRecord = database.media[routineMediaID] as? [String: Any]
        let scienceIDs = evidenceRecord.strings("scienceCitationIDs")
        let safetyIDs = evidenceRecord.strings("safetyCitationIDs")

        var titles: [String: String] = [:]
        var summaries: [String: String] = [:]
        for locale in Set(locales).union(["en"]) {
            titles[locale] = routine.localizedTitle(locale: locale)
            summaries[locale] = routine.localizedSummary(locale: locale)
        }

        return YogaRoutine(
            id: routine.routineId,
            minutes: routine.minutes,
            level: routine.level,
            intent: routine.intent,
            steps: steps,
            provenance: YogaRoutineProvenance(
                source: provenanceRecord.string("source"),
                license: provenanceRecord.string("license"),
                changes: provenanceRecord.string("changes"),
                sourceRefs: provenanceRecord.strings("sourceRefs"),
                isExactPublishedSequence: provenanceRecord.boolValue("isExactPublishedSequence") ?? false
            ),
            evidenceLevel: evidenceRecord.string("level"),
            evidenceNote: evidenceRecord.string("note"),
            science: scienceIDs.compactMap {
                makeEvidence(id: $0, database: database)
            },
            safety: safetyIDs.compactMap {
                makeEvidence(id: $0, database: database)
            },
            titles: titles,
            summaries: summaries,
            media: routineMediaRecord.map { makeMedia(mediaID: routineMediaID, record: $0) }
        )
    }

    private static func makeEvidence(
        id: String,
        database: Database
    ) -> YogaEvidenceReference? {
        guard let record = database.evidenceReferences[id] as? [String: Any] else {
            return nil
        }
        return YogaEvidenceReference(
            id: id,
            title: record.string("title"),
            authors: record.string("authors"),
            year: record.intValue("year") ?? 0,
            type: record.string("type"),
            url: record.string("url"),
            journal: record.string("journal")
        )
    }
}

private extension Dictionary where Key == String, Value == Any {
    func object(_ key: String) -> [String: Any] {
        self[key] as? [String: Any] ?? [:]
    }

    func string(_ key: String) -> String {
        self[key] as? String ?? ""
    }

    func strings(_ key: String) -> [String] {
        (self[key] as? [Any] ?? []).compactMap { $0 as? String }
    }

    func intValue(_ key: String) -> Int? {
        guard let value = self[key] else { return nil }
        if let number = value as? NSNumber { return number.intValue }
        if let int = value as? Int { return int }
        if let double = value as? Double { return Int(double) }
        return nil
    }

    func boolValue(_ key: String) -> Bool? {
        guard let value = self[key] else { return nil }
        if let number = value as? NSNumber { return number.boolValue }
        return value as? Bool
    }
}

/// Process-wide cache. The 18 MB database is decoded once; phone and Watch
/// screens then share the immutable snapshot.
public actor YogaCatalogCache {
    public static let shared = YogaCatalogCache()
    private var cached: YogaCatalog?

    public init() {}

    public func catalog() throws -> YogaCatalog {
        if let cached { return cached }
        let loaded = try YogaCatalogLoader.loadBundled()
        cached = loaded
        return loaded
    }
}
