import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// A user-authored routine saved from Find or Quick Lift. Built-in routines
/// are never mutated: creating and copying write a new row with a new plan ID.
/// Editing rewrites only the owner's existing custom row, in place. The payload
/// keeps the complete `WorkoutPlan` (movements, sets, reps, notes and
/// percentage loads) instead of reducing it to a template.
#if canImport(SwiftData)
@Model
#endif
public final class CustomRoutine {
    public var id: UUID = UUID()
    public var name: String = ""
    public var exerciseCount: Int = 0
    public var payloadData: Data = Data()
    public var payloadVersion: Int = CustomRoutinePayload.currentVersion
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var originDevice: String = ""
    public var deletedAt: Date?

    public init(id: UUID = UUID(), name: String = "", exerciseCount: Int = 0,
                payloadData: Data = Data(),
                payloadVersion: Int = CustomRoutinePayload.currentVersion,
                createdAt: Date = Date(), updatedAt: Date = Date(),
                originDevice: String = "", deletedAt: Date? = nil) {
        self.id = id
        self.name = name
        self.exerciseCount = exerciseCount
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.originDevice = originDevice
        self.deletedAt = deletedAt
    }

    public var isVisible: Bool { deletedAt == nil }

    public func decodedPlan() throws -> WorkoutPlan {
        try CustomRoutineCodec.decode(payloadData, version: payloadVersion)
    }
}

#if !canImport(SwiftData)
extension CustomRoutine: Equatable, Hashable {
    public static func == (lhs: CustomRoutine, rhs: CustomRoutine) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

/// Versioned payload for one saved routine. Keeping the full `WorkoutPlan`
/// preserves percentage prescriptions and notes that a simple template model
/// cannot represent.
public struct CustomRoutinePayload: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var plan: WorkoutPlan

    public init(plan: WorkoutPlan) {
        self.plan = plan
    }
}

public enum CustomRoutineCodecError: Error, Equatable, Sendable {
    case unsupportedVersion(Int)
}

public enum CustomRoutineCodec {
    public static func encode(_ plan: WorkoutPlan) throws -> Data {
        try JSONEncoder().encode(CustomRoutinePayload(plan: plan))
    }

    public static func decode(_ data: Data, version: Int) throws -> WorkoutPlan {
        guard version == CustomRoutinePayload.currentVersion else {
            throw CustomRoutineCodecError.unsupportedVersion(version)
        }
        return try JSONDecoder().decode(CustomRoutinePayload.self, from: data).plan
    }
}

/// Pure plan construction shared by "create from scratch" and "copy". Every
/// call produces a fresh custom plan ID and re-indexes items, so copying a
/// routine can never alias or rewrite the source plan.
public enum CustomRoutineFactory {
    public static let planIDPrefix = "custom-"

    public static func makePlan(name: String, items: [PlanItem],
                                scheme: WorkoutScheme = .strength,
                                flexibleScheme: Bool = false,
                                notes: String? = nil,
                                repLadder: [Int]? = nil,
                                id: UUID = UUID()) -> WorkoutPlan {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let reindexed = items.enumerated().map { index, item in
            PlanItem(id: index, movement: item.movement, reps: item.reps,
                     distanceM: item.distanceM, loadLb: item.loadLb,
                     loadLbFemale: item.loadLbFemale,
                     targetSets: item.targetSets, note: item.note,
                     loadPercentage: item.loadPercentage)
        }
        return WorkoutPlan(id: planIDPrefix + id.uuidString.lowercased(),
                           name: trimmed.isEmpty ? String(localized: "Workout", bundle: .module) : trimmed,
                           source: .user, scheme: scheme, items: reindexed,
                           notes: notes, flexibleScheme: flexibleScheme,
                           repLadder: repLadder)
    }

    /// A copy is a deep value copy with a new plan ID. The source plan itself
    /// is a value type and is never passed a mutable reference.
    public static func copy(_ plan: WorkoutPlan, name: String) -> WorkoutPlan {
        makePlan(name: name,
                 items: plan.items,
                 scheme: plan.scheme,
                 flexibleScheme: plan.flexibleScheme,
                 notes: plan.notes,
                 repLadder: plan.repLadder)
    }
}

#if canImport(SwiftData)
/// The single mutation boundary for saved custom routines. Reads and writes
/// happen on the main actor because SwiftData model rows are not Sendable.
@MainActor
public enum CustomRoutineStore {
    public static func all(in context: ModelContext) throws -> [CustomRoutine] {
        try context.fetch(FetchDescriptor<CustomRoutine>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\CustomRoutine.name),
                     SortDescriptor(\CustomRoutine.createdAt)]))
    }

    @discardableResult
    public static func create(_ plan: WorkoutPlan,
                              id: UUID = UUID(),
                              originDevice: String = "",
                              in context: ModelContext,
                              now: Date = Date()) throws -> CustomRoutine {
        let data = try CustomRoutineCodec.encode(plan)
        let row = CustomRoutine(id: id,
                                name: plan.name,
                                exerciseCount: plan.items.count,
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

    public static func plan(for routine: CustomRoutine) throws -> WorkoutPlan {
        try routine.decodedPlan()
    }

    /// Editing rewrites only the payload and display fields of the row the
    /// owner opened. The row keeps its identity, creation date, and origin so
    /// sessions and backups that point at it stay intact.
    @discardableResult
    public static func update(_ routine: CustomRoutine,
                              with plan: WorkoutPlan,
                              in context: ModelContext,
                              now: Date = Date()) throws -> CustomRoutine {
        let data = try CustomRoutineCodec.encode(plan)
        routine.name = plan.name
        routine.exerciseCount = plan.items.count
        routine.payloadData = data
        routine.payloadVersion = CustomRoutinePayload.currentVersion
        routine.updatedAt = now
        try context.save()
        return routine
    }

    /// Swipe-to-delete is a soft delete: the row and its complete plan stay in
    /// the store and in backups, and can be restored from the undo action.
    public static func softDelete(_ routine: CustomRoutine,
                                  in context: ModelContext,
                                  now: Date = Date()) throws {
        routine.deletedAt = now
        routine.updatedAt = now
        try context.save()
    }

    public static func restore(_ routine: CustomRoutine,
                               in context: ModelContext,
                               now: Date = Date()) throws {
        routine.deletedAt = nil
        routine.updatedAt = now
        try context.save()
    }
}
#endif
