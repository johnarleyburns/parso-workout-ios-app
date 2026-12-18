import Foundation

public enum DatabaseError: Error, CustomStringConvertible {
    case invalidDocument(String)
    case unknownPose(String)
    case unknownRoutine(String)
    case unknownFlow(String)
    case unknownEvidence(String)
    case unknownMedia(String)

    public var description: String {
        switch self {
        case .invalidDocument(let message): return "invalid document: \(message)"
        case .unknownPose(let id): return "unknown poseId: \(id)"
        case .unknownRoutine(let id): return "unknown routineId: \(id)"
        case .unknownFlow(let id): return "unknown flowId: \(id)"
        case .unknownEvidence(let id): return "unknown evidenceId: \(id)"
        case .unknownMedia(let id): return "unknown mediaId: \(id)"
        }
    }
}

public struct Pose {
    public let poseId: String
    public let data: [String: Any]

    public var source: [String: Any] { data.object("source") }
    public var classification: [String: Any] { data.object("classification") }
    public var annotation: [String: Any] { data.object("annotation") }
    public var media: [String: Any] { data.object("media") }
    public var sanskrit: String { source.string("sanskrit") }
    public var category: String { source.string("category") }
    public var directMuscles: [String] { annotation.strings("directMuscles") }
    public var indirectMuscles: [String] { annotation.strings("indirectMuscles") }
    public var stabilizers: [String] { annotation.strings("stabilizers") }
    public var safetyFlags: [String] { annotation.strings("safetyFlags") }
    public var movementPatterns: [String] { classification.strings("movementPatterns") }
    public var reviewStatus: String { annotation.string("reviewStatus").isEmpty ? "unreviewed" : annotation.string("reviewStatus") }
    public var localizationStatus: String { classification.string("status").isEmpty ? "pending" : classification.string("status") }

    public func localizedNameEntry(locale: String? = "en") -> [String: Any]? {
        let names = data.object("localizedNames")
        for candidate in LocaleSupport.candidates(locale) {
            if let entry = names[candidate] as? [String: Any] { return entry }
        }
        return nil
    }

    public func preferredName(locale: String? = "en") -> String {
        if let preferred = localizedNameEntry(locale: locale)?.string("preferred"),
           !preferred.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return preferred
        }
        let name = source.string("name")
        return name.isEmpty ? poseId : name
    }

    public func aliases(locale: String? = "en") -> [String] {
        localizedNameEntry(locale: locale)?.strings("aliases") ?? []
    }

    private func instructionValue(locale: String?, field: String) -> Any? {
        let instructions = data.object("localizedInstructions")
        for candidate in LocaleSupport.candidates(locale) {
            guard let entry = instructions[candidate] as? [String: Any] else { continue }
            if let value = entry[field], !isBlank(value) { return value }
        }
        return nil
    }

    public func description(locale: String? = "en") -> String {
        if let value = instructionValue(locale: locale, field: "description") as? String,
           !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return value
        }
        return source.string("description")
    }

    public func alignmentCues(locale: String? = "en") -> [String] {
        if let values = instructionValue(locale: locale, field: "alignmentCues") as? [Any] {
            let strings = values.compactMap { $0 as? String }
            if !strings.isEmpty { return strings }
        }
        return source.strings("alignmentCues")
    }

    public func modifications(locale: String? = "en") -> [String] {
        if let values = instructionValue(locale: locale, field: "modifications") as? [Any] {
            let strings = values.compactMap { $0 as? String }
            if !strings.isEmpty { return strings }
        }
        return source.strings("modifications")
    }

    public func avoidIf(locale: String? = "en") -> [String] {
        if let values = instructionValue(locale: locale, field: "avoidIf") as? [Any] {
            let strings = values.compactMap { $0 as? String }
            if !strings.isEmpty { return strings }
        }
        return source.strings("avoidIf")
    }

    public func breathCue(locale: String? = "en") -> String {
        if let value = instructionValue(locale: locale, field: "breathCue") as? String,
           !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return value
        }
        return source.string("breathCue")
    }

    public func goodFor() -> String { source.string("goodFor") }
}

public struct Flow {
    public let flowId: String
    public let data: [String: Any]

    public var title: String {
        let value = data.string("title")
        return value.isEmpty ? flowId : value
    }
    public var estimatedSec: Int { data.int("estimatedSec") }
    public var steps: [[String: Any]] { data.objects("steps") }
    public var totalSec: Int { steps.reduce(0) { $0 + $1.int("holdSec") } }
    public var durationMatches: Bool { totalSec == estimatedSec }
}

public struct ExpandedStep {
    public let index: Int
    public let section: String
    public let pose: Pose
    public let holdSec: Int
    public let side: String
    public let cue: String
    public let routineStepIndex: Int
    public let roundIndex: Int
    public let flowId: String?
    public let flowStepIndex: Int?
    public let scaled: Bool
}

public struct Routine {
    public let routineId: String
    public let data: [String: Any]

    public var title: String {
        let value = data.string("title")
        return value.isEmpty ? routineId : value
    }
    public var minutes: Int { data.int("minutes") }
    public var level: String { data.string("level") }
    public var intent: [String] { data.strings("intent") }
    public var steps: [[String: Any]] { data.objects("steps") }
    public var totalSec: Int { steps.reduce(0) { $0 + $1.int("holdSec") * $1.int("rounds", default: 1) } }
    public var declaredSec: Int { minutes * 60 }
    public var durationMatches: Bool { totalSec == declaredSec }
    public var evidence: [String: Any] { data.object("evidence") }

    public func localizedEntry(locale: String? = "en") -> [String: Any]? {
        let routines = data.object("localizedRoutines")
        for candidate in LocaleSupport.candidates(locale) {
            if let entry = routines[candidate] as? [String: Any] { return entry }
        }
        return nil
    }

    public func localizedTitle(locale: String? = "en") -> String {
        let value = localizedEntry(locale: locale)?.string("title") ?? ""
        return value.isEmpty ? title : value
    }

    public func localizedSummary(locale: String? = "en") -> String {
        localizedEntry(locale: locale)?.string("summary") ?? ""
    }

    public func expand(in database: Database) throws -> [ExpandedStep] {
        var expanded: [ExpandedStep] = []
        for (stepIndex, step) in steps.enumerated() {
            let rounds = max(1, step.int("rounds", default: 1))
            let section = step.string("section")
            let cue = step.string("cue")
            let side = step.string("side").isEmpty ? "none" : step.string("side")
            if let poseId = step["poseId"] as? String, !poseId.isEmpty {
                let pose = try database.pose(poseId)
                for roundIndex in 1...rounds {
                    expanded.append(ExpandedStep(
                        index: expanded.count + 1,
                        section: section,
                        pose: pose,
                        holdSec: step.int("holdSec"),
                        side: side,
                        cue: cue,
                        routineStepIndex: stepIndex + 1,
                        roundIndex: roundIndex,
                        flowId: nil,
                        flowStepIndex: nil,
                        scaled: false
                    ))
                }
                continue
            }
            let flow = try database.flow(step.string("flowId"))
            let blockSec = step["holdSec"] == nil ? flow.totalSec : step.int("holdSec")
            let holds = allocateHolds(total: blockSec, holds: flow.steps.map { $0.int("holdSec") })
            let scaled = blockSec != flow.totalSec
            for roundIndex in 1...rounds {
                for (flowIndex, flowStep) in flow.steps.enumerated() {
                    let pose = try database.pose(flowStep.string("poseId"))
                    expanded.append(ExpandedStep(
                        index: expanded.count + 1,
                        section: flowStep.string("section").isEmpty ? section : flowStep.string("section"),
                        pose: pose,
                        holdSec: holds[flowIndex],
                        side: flowStep.string("side").isEmpty ? "none" : flowStep.string("side"),
                        cue: flowStep.string("cue").isEmpty ? cue : flowStep.string("cue"),
                        routineStepIndex: stepIndex + 1,
                        roundIndex: roundIndex,
                        flowId: flow.flowId,
                        flowStepIndex: flowIndex + 1,
                        scaled: scaled
                    ))
                }
            }
        }
        return expanded
    }
}

private func allocateHolds(total: Int, holds: [Int]) -> [Int] {
    guard !holds.isEmpty else { return [] }
    let sourceTotal = holds.reduce(0, +)
    if sourceTotal == total { return holds }
    guard sourceTotal > 0 else { return [total] + Array(repeating: 0, count: holds.count - 1) }
    let raw = holds.map { Double($0) * Double(total) / Double(sourceTotal) }
    var allocated = raw.map { Int(floor($0)) }
    var remainder = total - allocated.reduce(0, +)
    let order = raw.indices.sorted {
        let left = raw[$0] - Double(allocated[$0])
        let right = raw[$1] - Double(allocated[$1])
        return left == right ? $0 < $1 : left > right
    }
    for index in order {
        if remainder <= 0 { break }
        allocated[index] += 1
        remainder -= 1
    }
    return allocated
}

public struct Database {
    public let document: [String: Any]
    public let poses: [String: Pose]
    public let routines: [String: Routine]
    public let flows: [String: Flow]

    public init(document: [String: Any]) throws {
        guard let posesObject = document["poses"] as? [String: Any] else {
            throw DatabaseError.invalidDocument("missing poses object")
        }
        guard let routinesObject = document["routines"] as? [String: Any] else {
            throw DatabaseError.invalidDocument("missing routines object")
        }
        guard let flowsObject = document["flows"] as? [String: Any] else {
            throw DatabaseError.invalidDocument("missing flows object")
        }
        var poses: [String: Pose] = [:]
        for (key, value) in posesObject {
            if let record = value as? [String: Any] { poses[key] = Pose(poseId: key, data: record) }
        }
        var routines: [String: Routine] = [:]
        for (key, value) in routinesObject {
            if let record = value as? [String: Any] { routines[key] = Routine(routineId: key, data: record) }
        }
        var flows: [String: Flow] = [:]
        for (key, value) in flowsObject {
            if let record = value as? [String: Any] { flows[key] = Flow(flowId: key, data: record) }
        }
        self.document = document
        self.poses = poses
        self.routines = routines
        self.flows = flows
    }

    public static func load(from url: URL) throws -> Database {
        try load(data: Data(contentsOf: url))
    }

    public static func load(data: Data) throws -> Database {
        let object = try JSONSerialization.jsonObject(with: data, options: [])
        guard let document = object as? [String: Any] else {
            throw DatabaseError.invalidDocument("root must be an object")
        }
        return try Database(document: document)
    }

    public var metadata: [String: Any] { document.object("metadata") }
    public var schemaVersion: String { metadata.string("schemaVersion") }
    public var releaseStatus: String { metadata.string("releaseStatus") }
    public var licenses: [String: Any] { metadata.object("licenses") }
    public var defaultLocale: String {
        let value = metadata.object("localization").string("defaultLocale")
        return value.isEmpty ? "en" : value
    }
    public var locales: [String] { metadata.object("localization").strings("supportedLocales") }
    public var muscleOntology: [String] { document.strings("muscleOntology") }
    public var movementPatterns: [String] { document.strings("movementPatterns") }
    public var evidenceReferences: [String: Any] { document.object("evidence").object("references") }
    public var media: [String: Any] { document.object("media") }
    public var translations: [String: Any] { document.object("translations") }

    public func pose(_ poseId: String) throws -> Pose {
        guard let value = poses[poseId] else { throw DatabaseError.unknownPose(poseId) }
        return value
    }

    public func routine(_ routineId: String) throws -> Routine {
        guard let value = routines[routineId] else { throw DatabaseError.unknownRoutine(routineId) }
        return value
    }

    public func flow(_ flowId: String) throws -> Flow {
        guard let value = flows[flowId] else { throw DatabaseError.unknownFlow(flowId) }
        return value
    }

    public func evidence(_ referenceId: String) throws -> [String: Any] {
        guard let value = evidenceReferences[referenceId] as? [String: Any] else {
            throw DatabaseError.unknownEvidence(referenceId)
        }
        return value
    }

    public func mediaEntry(_ mediaId: String) throws -> [String: Any] {
        guard let value = media[mediaId] as? [String: Any] else {
            throw DatabaseError.unknownMedia(mediaId)
        }
        return value
    }

    public func searchPoses(
        _ query: String = "",
        locale: String? = "en",
        muscle: String? = nil,
        pattern: String? = nil,
        limit: Int? = nil
    ) -> [Pose] {
        let needle = LocaleSupport.searchable(query)
        var results = poses.values.filter { pose in
            if let muscle, !(pose.directMuscles + pose.indirectMuscles + pose.stabilizers).contains(muscle) {
                return false
            }
            if let pattern, !pose.movementPatterns.contains(pattern) { return false }
            if needle.isEmpty { return true }
            let values = [pose.poseId, pose.source.string("name"), pose.sanskrit, pose.preferredName(locale: locale)]
                + pose.aliases(locale: locale)
                + pose.source.strings("altNames")
                + [pose.goodFor()]
            return values.contains { LocaleSupport.searchable($0).contains(needle) }
        }
        results.sort {
            let left = $0.preferredName(locale: locale)
            let right = $1.preferredName(locale: locale)
            return left == right ? $0.poseId < $1.poseId : left.localizedCaseInsensitiveCompare(right) == .orderedAscending
        }
        if let limit { return Array(results.prefix(limit)) }
        return results
    }

    public func searchRoutines(
        _ query: String = "",
        locale: String? = "en",
        intent: String? = nil,
        level: String? = nil,
        limit: Int? = nil
    ) -> [Routine] {
        let needle = LocaleSupport.searchable(query)
        var results = routines.values.filter { routine in
            if let intent, !routine.intent.contains(intent) { return false }
            if let level, routine.level != level { return false }
            if needle.isEmpty { return true }
            let values = [
                routine.routineId,
                routine.localizedTitle(locale: locale),
                routine.localizedSummary(locale: locale),
            ] + routine.intent
            return values.contains { LocaleSupport.searchable($0).contains(needle) }
        }
        results.sort { $0.routineId < $1.routineId }
        if let limit { return Array(results.prefix(limit)) }
        return results
    }

    public func posesForMuscle(_ muscle: String) -> [Pose] {
        poses.values.filter { $0.directMuscles.contains(muscle) }
    }

    public func posesForPattern(_ pattern: String) -> [Pose] {
        poses.values.filter { $0.movementPatterns.contains(pattern) }
    }

    public func routinesForIntent(_ intent: String) -> [Routine] {
        routines.values.filter { $0.intent.contains(intent) }
    }

    public func validate() -> [String] {
        var errors: [String] = []
        let metadata = metadata
        let locales = Set(locales)
        let muscles = Set(muscleOntology)
        let patterns = Set(movementPatterns)
        let evidence = evidenceReferences
        let media = media

        if metadata.string("schemaVersion").isEmpty { errors.append("metadata: missing schemaVersion") }
        let counts = metadata.object("counts")
        for (field, actual) in [
            ("poses", poses.count), ("routines", routines.count),
            ("flows", flows.count), ("media", media.count),
        ] {
            if counts.int(field, default: -1) != actual {
                errors.append("metadata.counts.\(field): expected \(actual), found \(counts.int(field, default: -1))")
            }
        }
        if metadata["licenses"] == nil { errors.append("metadata.licenses: missing") }
        if !locales.contains(defaultLocale) { errors.append("metadata.localization.defaultLocale is not supported") }
        if locales.isEmpty { errors.append("metadata.localization.supportedLocales: empty") }
        if metadata.object("localization").string("fallbackPolicy").isEmpty {
            errors.append("metadata.localization.fallbackPolicy: missing")
        }

        for (poseId, pose) in poses {
            let prefix = "poses.\(poseId)"
            if pose.data.string("poseId") != poseId { errors.append("\(prefix): poseId/key mismatch") }
            if poseId.range(of: "^[a-z0-9][a-z0-9-]*$", options: .regularExpression) == nil {
                errors.append("\(prefix): invalid poseId format")
            }
            let source = pose.source
            for field in ["name", "description", "license"] where !requiredString(source, field) {
                errors.append("\(prefix).source: missing \(field)")
            }
            let license = source.string("license")
            if !["CC-BY-4.0", "CC-BY-SA-4.0"].contains(license) {
                errors.append("\(prefix).source: unexpected license")
            }
            let sourceRefs = source.strings("sourceRefs")
            if sourceRefs.isEmpty { errors.append("\(prefix).source.sourceRefs: empty") }
            if license == "CC-BY-SA-4.0" && !sourceRefs.contains(where: { $0.hasPrefix("open-yoga-poses:") }) {
                errors.append("\(prefix).source: OYP license without OYP sourceRef")
            }
            if license == "CC-BY-4.0" && !sourceRefs.contains(where: { $0.hasPrefix("fydb:authored:") }) {
                errors.append("\(prefix).source: authored license without authored sourceRef")
            }
            if source.int("defaultHoldSec") < 1 { errors.append("\(prefix).source: invalid defaultHoldSec") }

            let classification = pose.classification
            if !Database.bodyPositions.contains(classification.string("bodyPosition")) {
                errors.append("\(prefix).classification: invalid bodyPosition")
            }
            for pattern in pose.movementPatterns where !patterns.contains(pattern) {
                errors.append("\(prefix).classification: unknown movement pattern \(pattern)")
            }
            if !Database.planes.contains(classification.string("plane")) {
                errors.append("\(prefix).classification: invalid plane")
            }
            if !Database.symmetries.contains(classification.string("symmetry")) {
                errors.append("\(prefix).classification: invalid symmetry")
            }
            if !Database.intensities.contains(classification.string("intensity")) {
                errors.append("\(prefix).classification: invalid intensity")
            }
            if !Database.loads.contains(classification.string("load")) {
                errors.append("\(prefix).classification: invalid load")
            }
            for (group, values) in [
                ("directMuscles", pose.directMuscles),
                ("indirectMuscles", pose.indirectMuscles),
                ("stabilizers", pose.stabilizers),
            ] {
                for muscle in values where !muscles.contains(muscle) {
                    errors.append("\(prefix).annotation: unknown \(group) muscle \(muscle)")
                }
            }
            if !Database.confidences.contains(pose.annotation.string("confidence")) {
                errors.append("\(prefix).annotation: invalid confidence")
            }
            if !Database.reviewStatuses.contains(pose.annotation.string("reviewStatus")) {
                errors.append("\(prefix).annotation: invalid reviewStatus")
            }
            for flag in pose.safetyFlags where !Database.safetyFlags.contains(flag) {
                errors.append("\(prefix).annotation: unknown safety flag \(flag)")
            }
            for referenceId in pose.annotation.strings("evidenceRefs") where evidence[referenceId] == nil {
                errors.append("\(prefix).annotation: unknown evidence \(referenceId)")
            }
            if !Database.mediaStatuses.contains(pose.media.string("status")) {
                errors.append("\(prefix).media: invalid status")
            }
            for mediaId in pose.media.strings("mediaIds") where media[mediaId] == nil {
                errors.append("\(prefix).media: unknown mediaId \(mediaId)")
            }
            if let variantOf = pose.data["variantOf"] as? String, !variantOf.isEmpty, poses[variantOf] == nil {
                errors.append("\(prefix): unknown variantOf \(variantOf)")
            }
        }

        for (flowId, flow) in flows {
            let prefix = "flows.\(flowId)"
            if flow.data.string("flowId") != flowId { errors.append("\(prefix): flowId/key mismatch") }
            if flow.data.string("title").isEmpty { errors.append("\(prefix): missing title") }
            if flow.estimatedSec < 1 { errors.append("\(prefix): invalid estimatedSec") }
            if flow.data.string("source").isEmpty { errors.append("\(prefix): missing source") }
            if flow.data.string("license").isEmpty { errors.append("\(prefix): missing license") }
            if flow.steps.isEmpty { errors.append("\(prefix): empty steps") }
            for (index, step) in flow.steps.enumerated() {
                let position = index + 1
                if poses[step.string("poseId")] == nil {
                    errors.append("\(prefix).steps[\(position)]: unknown poseId \(step.string("poseId"))")
                }
                if step.int("holdSec") < 1 { errors.append("\(prefix).steps[\(position)]: invalid holdSec") }
                if !Database.sides.contains(step.string("side")) {
                    errors.append("\(prefix).steps[\(position)]: invalid side")
                }
                if step.string("cue").isEmpty { errors.append("\(prefix).steps[\(position)]: missing cue") }
            }
            if !flow.durationMatches {
                errors.append("\(prefix): step total \(flow.totalSec)s != estimatedSec \(flow.estimatedSec)s")
            }
        }

        for (routineId, routine) in routines {
            let prefix = "routines.\(routineId)"
            if routine.data.string("routineId") != routineId { errors.append("\(prefix): routineId/key mismatch") }
            if routine.data.string("title").isEmpty { errors.append("\(prefix): missing title") }
            if routine.minutes < 1 { errors.append("\(prefix): invalid minutes") }
            if routine.data.string("level").isEmpty { errors.append("\(prefix): missing level") }
            if routine.data["intent"] as? [Any] == nil { errors.append("\(prefix): intent must be an array") }
            if routine.data["provenance"] as? [String: Any] == nil {
                errors.append("\(prefix): provenance must be an object")
            }
            if routine.evidence.string("level").isEmpty { errors.append("\(prefix): evidence.level missing") }
            for field in ["scienceCitationIDs", "safetyCitationIDs"] {
                for referenceId in routine.evidence.strings(field) where evidence[referenceId] == nil {
                    errors.append("\(prefix): unknown \(field) \(referenceId)")
                }
            }
            if routine.steps.isEmpty { errors.append("\(prefix): empty steps") }
            for (index, step) in routine.steps.enumerated() {
                let position = index + 1
                let hasPose = step["poseId"] != nil
                let hasFlow = step["flowId"] != nil
                if hasPose == hasFlow {
                    errors.append("\(prefix).steps[\(position)]: must have exactly one of poseId/flowId")
                }
                if hasPose && poses[step.string("poseId")] == nil {
                    errors.append("\(prefix).steps[\(position)]: unknown poseId \(step.string("poseId"))")
                }
                if hasFlow && flows[step.string("flowId")] == nil {
                    errors.append("\(prefix).steps[\(position)]: unknown flowId \(step.string("flowId"))")
                }
                if step.int("holdSec") < 1 { errors.append("\(prefix).steps[\(position)]: invalid holdSec") }
                if step.int("rounds", default: 1) < 1 { errors.append("\(prefix).steps[\(position)]: invalid rounds") }
                if !Database.sides.contains(step.string("side")) {
                    errors.append("\(prefix).steps[\(position)]: invalid side")
                }
                if step.string("section").isEmpty {
                    errors.append("\(prefix).steps[\(position)]: missing section")
                }
                if step.string("cue").isEmpty { errors.append("\(prefix).steps[\(position)]: missing cue") }
            }
            if !routine.durationMatches {
                errors.append("\(prefix): step total \(routine.totalSec)s != minutes \(routine.minutes)min")
            }
        }

        if document["evidence"] as? [String: Any] == nil {
            errors.append("evidence: missing")
        } else if let evidenceBlock = document["evidence"] as? [String: Any] {
            if evidenceBlock["claims"] as? [String: Any] == nil {
                errors.append("evidence.claims: must be an object")
            }
            for (referenceId, value) in evidence {
                let prefix = "evidence.references.\(referenceId)"
                guard let reference = value as? [String: Any] else {
                    errors.append("\(prefix): must be an object")
                    continue
                }
                if reference.string("id") != referenceId { errors.append("\(prefix): id/key mismatch") }
                if reference.string("title").isEmpty { errors.append("\(prefix): missing title") }
                if reference.int("year") == 0 { errors.append("\(prefix): missing year") }
                if reference.string("type").isEmpty { errors.append("\(prefix): missing type") }
                if ["doi", "pmid", "url"].allSatisfy({ reference.string($0).isEmpty }) {
                    errors.append("\(prefix): needs a DOI, PMID, or URL")
                }
            }
        }

        for (mediaId, value) in media {
            let prefix = "media.\(mediaId)"
            guard let entry = value as? [String: Any] else {
                errors.append("\(prefix): must be an object")
                continue
            }
            if entry.string("mediaId") != mediaId { errors.append("\(prefix): mediaId/key mismatch") }
            let poseId = entry.string("poseId")
            let routineId = entry.string("routineId")
            if poseId.isEmpty && routineId.isEmpty {
                errors.append("\(prefix): missing poseId or routineId")
            } else if !poseId.isEmpty, poses[poseId] == nil {
                errors.append("\(prefix): unknown poseId \(poseId)")
            } else if !routineId.isEmpty, routines[routineId] == nil {
                errors.append("\(prefix): unknown routineId \(routineId)")
            }
            for field in [
                "type", "source", "filePageUrl", "sourceUrl", "author", "license",
                "licenseUrl", "attributionText", "sha256", "mimeType", "altText",
                "modelReleaseStatus", "reviewStatus", "status",
            ] where entry.string(field).isEmpty {
                errors.append("\(prefix): missing \(field)")
            }
            let licenseName = entry.string("license").uppercased()
            if ["NC", "ND", "GFDL"].contains(where: { licenseName.contains($0) }) {
                errors.append("\(prefix): disallowed media license \(entry.string("license"))")
            }
            if !Database.mediaStatuses.contains(entry.string("status")) {
                errors.append("\(prefix): invalid status")
            }
        }

        return errors
    }

    private static let bodyPositions: Set<String> = [
        "standing", "seated", "supine", "prone", "kneeling", "floor", "inverted",
        "arm_balance", "chair", "transition", "breath",
    ]
    private static let planes: Set<String> = ["sagittal", "frontal", "transverse", "multi"]
    private static let symmetries: Set<String> = ["bilateral", "unilateral", "alternating"]
    private static let intensities: Set<String> = ["gentle", "moderate", "vigorous"]
    private static let loads: Set<String> = ["bodyweight", "prop_supported", "chair_supported"]
    private static let confidences: Set<String> = ["none", "low", "medium", "high"]
    private static let safetyFlags: Set<String> = [
        "wrist_load", "knee_tracking", "neck_extension", "inversion", "heat",
        "balance_risk", "pregnancy_caution", "osteoporosis_caution",
        "recent_surgery_caution",
    ]
    private static let reviewStatuses: Set<String> = [
        "reviewed", "provisional", "machineTranslated", "unresolved", "unreviewed",
        "pending",
    ]
    private static let mediaStatuses: Set<String> = ["no-media", "queued", "approved"]
    private static let sides: Set<String> = ["none", "right", "left"]
}
