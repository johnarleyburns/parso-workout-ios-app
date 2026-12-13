import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// One pose inside a saved Yoga routine. The pose ID is the stable fydb++ key;
/// hold, side, cue, and section are the owner's choices at save time.
public struct CustomYogaRoutineStep: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var poseID: String
    public var holdSeconds: Int
    public var side: String
    public var cue: String
    public var section: String

    public init(id: UUID = UUID(), poseID: String, holdSeconds: Int,
                side: String = "none", cue: String = "", section: String = "") {
        self.id = id
        self.poseID = poseID
        self.holdSeconds = max(1, holdSeconds)
        self.side = side
        self.cue = cue
        self.section = section
    }
}

/// Versioned payload for a user-authored Yoga routine. Keeping the pose IDs
/// and holds (rather than a rendered `YogaPose` snapshot) lets the app resolve
/// localized names, photos, and instructions from the current catalog.
public struct CustomYogaRoutinePayload: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var title: String
    public var summary: String
    public var level: String
    public var steps: [CustomYogaRoutineStep]

    public init(title: String, summary: String = "", level: String = "custom",
                steps: [CustomYogaRoutineStep] = []) {
        self.title = title
        self.summary = summary
        self.level = level
        self.steps = steps
    }
}

public enum CustomYogaRoutineCodecError: Error, Equatable, Sendable {
    case unsupportedVersion(Int)
}

public enum CustomYogaRoutineCodec {
    public static func encode(_ payload: CustomYogaRoutinePayload) throws -> Data {
        try JSONEncoder().encode(payload)
    }

    public static func decode(_ data: Data, version: Int) throws -> CustomYogaRoutinePayload {
        guard version == CustomYogaRoutinePayload.currentVersion else {
            throw CustomYogaRoutineCodecError.unsupportedVersion(version)
        }
        return try JSONDecoder().decode(CustomYogaRoutinePayload.self, from: data)
    }
}

public enum CustomYogaRoutineFactory {
    public static let planIDPrefix = "custom-yoga-"

    /// A copy keeps the source order, holds, and display copy, but gets its own
    /// payload so editing the copy can never mutate the built-in routine.
    public static func copy(_ plan: YogaRoutinePlan,
                            title: String? = nil) -> CustomYogaRoutinePayload {
        CustomYogaRoutinePayload(
            title: title ?? plan.title,
            summary: plan.summary,
            level: plan.level,
            steps: plan.steps.map { step in
                CustomYogaRoutineStep(
                    poseID: step.pose.id,
                    holdSeconds: step.holdSeconds,
                    side: step.side,
                    cue: step.cue,
                    section: step.section)
            })
    }

    /// Resolves a saved payload against the bundled catalog. A pose removed by
    /// a future catalog update is skipped from the runnable plan but remains in
    /// the stored payload, so no owner-authored step is destroyed.
    public static func plan(id: UUID,
                            payload: CustomYogaRoutinePayload,
                            catalog: YogaCatalog) -> YogaRoutinePlan {
        var steps: [YogaRoutinePlan.Step] = []
        steps.reserveCapacity(payload.steps.count)
        for step in payload.steps {
            guard let pose = catalog.pose(step.poseID) else { continue }
            steps.append(
                YogaRoutinePlan.Step(
                    id: steps.count,
                    pose: pose,
                    holdSeconds: max(1, step.holdSeconds),
                    side: step.side,
                    cue: step.cue,
                    section: step.section))
        }
        let title = payload.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return YogaRoutinePlan(
            id: planIDPrefix + id.uuidString.lowercased(),
            title: title.isEmpty ? String(localized: "Yoga", bundle: .module) : title,
            summary: payload.summary,
            level: payload.level.isEmpty ? "custom" : payload.level,
            steps: steps)
    }
}

#if canImport(SwiftData)
@Model
#endif
public final class CustomYogaRoutine {
    public var id: UUID = UUID()
    public var name: String = ""
    public var stepCount: Int = 0
    public var payloadData: Data = Data()
    public var payloadVersion: Int = CustomYogaRoutinePayload.currentVersion
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""
    public var deletedAt: Date?

    public init(id: UUID = UUID(), name: String = "", stepCount: Int = 0,
                payloadData: Data = Data(),
                payloadVersion: Int = CustomYogaRoutinePayload.currentVersion,
                createdAt: Date = Date(), updatedAt: Date = Date(),
                originDevice: String = "", deletedAt: Date? = nil) {
        self.id = id
        self.name = name
        self.stepCount = stepCount
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
        self.deletedAt = deletedAt
    }

    public var isVisible: Bool { deletedAt == nil }

    public func decodedPayload() throws -> CustomYogaRoutinePayload {
        try CustomYogaRoutineCodec.decode(payloadData, version: payloadVersion)
    }
}

#if !canImport(SwiftData)
extension CustomYogaRoutine: Equatable, Hashable {
    public static func == (lhs: CustomYogaRoutine, rhs: CustomYogaRoutine) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

#if canImport(SwiftData)
/// The single mutation boundary for saved Yoga routines. Like custom strength
/// routines, reads and writes stay on the main actor because SwiftData rows
/// are not Sendable.
@MainActor
public enum CustomYogaRoutineStore {
    public static func all(in context: ModelContext) throws -> [CustomYogaRoutine] {
        try context.fetch(FetchDescriptor<CustomYogaRoutine>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\CustomYogaRoutine.name),
                     SortDescriptor(\CustomYogaRoutine.createdAt)]))
    }

    @discardableResult
    public static func create(_ payload: CustomYogaRoutinePayload,
                              id: UUID = UUID(),
                              originDevice: String = "",
                              in context: ModelContext,
                              now: Date = Date()) throws -> CustomYogaRoutine {
        let data = try CustomYogaRoutineCodec.encode(payload)
        let row = CustomYogaRoutine(
            id: id,
            name: payload.title,
            stepCount: payload.steps.count,
            payloadData: data,
            createdAt: now,
            updatedAt: now,
            originDevice: originDevice)
        context.insert(row)
        do {
            try context.save()
        } catch {
            context.delete(row)
            throw error
        }
        return row
    }

    @discardableResult
    public static func update(_ routine: CustomYogaRoutine,
                              with payload: CustomYogaRoutinePayload,
                              in context: ModelContext,
                              now: Date = Date()) throws -> CustomYogaRoutine {
        let data = try CustomYogaRoutineCodec.encode(payload)
        routine.name = payload.title
        routine.stepCount = payload.steps.count
        routine.payloadData = data
        routine.payloadVersion = CustomYogaRoutinePayload.currentVersion
        routine.updatedAt = now
        try context.save()
        return routine
    }

    public static func payload(for routine: CustomYogaRoutine) throws -> CustomYogaRoutinePayload {
        try routine.decodedPayload()
    }

    public static func plan(for routine: CustomYogaRoutine,
                            catalog: YogaCatalog) throws -> YogaRoutinePlan {
        let payload = try routine.decodedPayload()
        return CustomYogaRoutineFactory.plan(id: routine.id, payload: payload, catalog: catalog)
    }

    /// Swipe-to-delete is a soft delete so the routine and its full payload
    /// remain in the store and in every archive, with an undo path.
    public static func softDelete(_ routine: CustomYogaRoutine,
                                  in context: ModelContext,
                                  now: Date = Date()) throws {
        routine.deletedAt = now
        routine.updatedAt = now
        try context.save()
    }

    public static func restore(_ routine: CustomYogaRoutine,
                               in context: ModelContext,
                               now: Date = Date()) throws {
        routine.deletedAt = nil
        routine.updatedAt = now
        try context.save()
    }
}
#endif
