import Foundation

#if canImport(SwiftData)
import SwiftData

/// Idempotent local persistence for mindfulness sessions. The stable session
/// UUID is the sync identity, so a replayed Watch completion or duplicate save
/// never creates a second history row.
@MainActor
public enum MindfulnessSessionStore {
    public static func contains(id: UUID, in context: ModelContext) throws -> Bool {
        var descriptor = FetchDescriptor<MindfulnessSession>(
            predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try !context.fetch(descriptor).isEmpty
    }

    public static func existing(id: UUID, in context: ModelContext) throws -> MindfulnessSession? {
        var descriptor = FetchDescriptor<MindfulnessSession>(
            predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Inserts and saves only when the stable UUID is not already present.
    /// Returns true when a new row was written.
    @discardableResult
    public static func saveIfAbsent(_ session: MindfulnessSession,
                                    in context: ModelContext) throws -> Bool {
        if try contains(id: session.id, in: context) { return false }
        context.insert(session)
        try context.save()
        return true
    }

    public static func save(_ session: MindfulnessSession,
                            in context: ModelContext) throws {
        context.insert(session)
        try context.save()
    }

    public static func all(in context: ModelContext) throws -> [MindfulnessSession] {
        try context.fetch(FetchDescriptor<MindfulnessSession>(
            sortBy: [SortDescriptor(\.start, order: .reverse)]))
    }
}
#endif
