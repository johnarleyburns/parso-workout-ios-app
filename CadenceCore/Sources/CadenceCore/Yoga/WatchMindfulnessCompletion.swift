import Foundation

/// Durable, versioned handoff for a yoga or meditation session completed on
/// Apple Watch. The UUID belongs to the local `MindfulnessSession`, so replaying
/// the payload can never create a duplicate phone row.
public struct WatchMindfulnessCompletion: Codable, Equatable, Sendable, Identifiable {
    public static let currentVersion = 1

    public let version: Int
    public let id: UUID
    public let kindRaw: String
    public let start: Date
    public let endedAt: Date
    public let plannedDurationSeconds: Int
    public let practiceSeconds: Double
    public let routineID: String?
    public let routineTitle: String?
    public let completedSteps: Int
    public let totalSteps: Int
    public let sourceRaw: String
    public let notes: String?
    public let isLogged: Bool
    public let updatedAt: Date

    public init(id: UUID = UUID(),
                kind: MindfulnessPracticeKind,
                start: Date,
                endedAt: Date,
                plannedDurationSeconds: Int,
                practiceSeconds: Double,
                routineID: String? = nil,
                routineTitle: String? = nil,
                completedSteps: Int = 0,
                totalSteps: Int = 0,
                source: MindfulnessSource = .watch,
                notes: String? = nil,
                isLogged: Bool = true,
                updatedAt: Date = Date(),
                version: Int = currentVersion) {
        self.version = version
        self.id = id
        self.kindRaw = kind.rawValue
        self.start = start
        self.endedAt = endedAt
        self.plannedDurationSeconds = plannedDurationSeconds
        self.practiceSeconds = practiceSeconds
        self.routineID = routineID
        self.routineTitle = routineTitle
        self.completedSteps = completedSteps
        self.totalSteps = totalSteps
        self.sourceRaw = source.rawValue
        self.notes = notes
        self.isLogged = isLogged
        self.updatedAt = updatedAt
    }

    public func encoded() throws -> Data { try JSONEncoder().encode(self) }

    public static func decode(_ data: Data) throws -> Self {
        let value = try JSONDecoder().decode(Self.self, from: data)
        guard value.version == currentVersion else {
            throw DecodeError.unsupportedVersion(value.version)
        }
        return value
    }

    public enum DecodeError: Error, Equatable { case unsupportedVersion(Int) }

    #if canImport(SwiftData)
    public func makeSession() -> MindfulnessSession {
        let session = MindfulnessSession(
            id: id,
            kind: MindfulnessPracticeKind(rawValue: kindRaw) ?? .yoga,
            start: start,
            endedAt: endedAt,
            plannedDurationSeconds: plannedDurationSeconds,
            practiceSeconds: practiceSeconds,
            routineID: routineID,
            routineTitle: routineTitle,
            completedSteps: completedSteps,
            totalSteps: totalSteps,
            source: MindfulnessSource(rawValue: sourceRaw) ?? .watch,
            notes: notes,
            isLogged: isLogged,
            updatedAt: updatedAt)
        return session
    }
    #endif
}
