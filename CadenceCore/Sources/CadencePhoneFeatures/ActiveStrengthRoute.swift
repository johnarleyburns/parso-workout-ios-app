import Foundation

/// Single-sheet routing cases for active strength tools. Views capture stable
/// IDs/drafts in an `ActiveStrengthContext` and re-resolve them before applying.
public enum ActiveStrengthRoute: String, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case add
    case suggestion
    case exerciseActions
    case swap
    case info
    case plateMath
    case equipment
    case addPartner
    case roster
    case chooseTurn

    public var id: String { rawValue }
    public var sheetIdentity: String { "activeStrength.\(rawValue)" }
}

public struct ActiveStrengthContext: Equatable, Sendable {
    public let sessionID: UUID
    public let plannedSlotID: UUID?
    public let exerciseID: UUID
    public let performerID: UUID?
    public let pendingOrdinal: Int
    public let revision: String
    public let draftWeightText: String
    public let draftReps: Int

    public init(sessionID: UUID, plannedSlotID: UUID?, exerciseID: UUID,
                performerID: UUID?, pendingOrdinal: Int, revision: String,
                draftWeightText: String, draftReps: Int) {
        self.sessionID = sessionID
        self.plannedSlotID = plannedSlotID
        self.exerciseID = exerciseID
        self.performerID = performerID
        self.pendingOrdinal = max(0, pendingOrdinal)
        self.revision = revision
        self.draftWeightText = draftWeightText
        self.draftReps = max(0, draftReps)
    }

    public static let staleMessage = "Workout changed. Review again."
}
