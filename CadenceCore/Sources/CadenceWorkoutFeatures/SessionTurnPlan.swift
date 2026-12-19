import CadenceCore
import Foundation

/// Typed owner identity for a strength turn. The recording owner maps to the
/// existing nil performerID only at the domain persistence boundary.
public enum SessionTurnOwner: Hashable, Codable, Sendable {
    case me
    case partner(UUID)

    public var performerID: UUID? {
        switch self {
        case .me: return nil
        case .partner(let id): return id
        }
    }

    public init(performerID: UUID?) {
        if let performerID { self = .partner(performerID) } else { self = .me }
    }
}

public struct SessionTurnAdvance: Equatable, Sendable {
    public let accepted: Bool
    public let restDue: Bool
    public let next: SessionTurnOwner?
    public let completedRound: Int?
    public let startedRound: Int?
    public let consumedOverride: Bool
}

/// Persistable roster and turn state: roster order, staged order effective at the
/// next round boundary, current movement/round, remaining eligible participants
/// and an optional one-time override. Pure value type so relaunch/sync tests can
/// verify rounds never silently reorder.
public struct SessionTurnPlan: Equatable, Sendable, Codable {
    public var currentMovementID: UUID?
    public private(set) var rosterOrder: [SessionTurnOwner]
    public private(set) var pendingOrder: [SessionTurnOwner]
    public private(set) var roundOrdinal: Int
    public private(set) var remaining: [SessionTurnOwner]
    public private(set) var oneTimeOverride: SessionTurnOwner?
    public private(set) var hasStartedTraining: Bool
    public private(set) var inactive: Set<SessionTurnOwner>
    public private(set) var completedThisRound: Set<SessionTurnOwner>

    public var activeTurn: SessionTurnOwner? { remaining.first }
    public var isCurrentRoundRoundOnlyQueue: Bool { remaining.count < eligibleRoster.count }

    public var eligibleRoster: [SessionTurnOwner] {
        rosterOrder.filter { !inactive.contains($0) }
    }

    public init(rosterOrder: [SessionTurnOwner],
                currentMovementID: UUID? = nil,
                inactive: Set<SessionTurnOwner> = []) {
        let unique: [SessionTurnOwner] = rosterOrder.reduce(into: []) { result, owner in
            if !result.contains(where: { $0 == owner }) { result.append(owner) }
        }
        let roster: [SessionTurnOwner] = unique.isEmpty ? [.me] : unique
        self.currentMovementID = currentMovementID
        self.rosterOrder = roster
        self.pendingOrder = roster
        self.roundOrdinal = 1
        self.inactive = inactive
        self.remaining = roster.filter { !inactive.contains($0) }
        self.oneTimeOverride = nil
        self.hasStartedTraining = false
        self.completedThisRound = []
    }

    /// Stage an order change. Before the first working set, confirming applies
    /// it immediately; after training has started it takes effect at the next
    /// round boundary without disturbing the current round queue.
    @discardableResult
    public mutating func stageOrder(_ newOrder: [SessionTurnOwner]) -> Int {
        let filtered = newOrder.filter { eligibleRoster.contains($0) }
        var normalized = filtered
        for owner in eligibleRoster where !normalized.contains(owner) {
            normalized.append(owner)
        }
        guard !normalized.isEmpty else { return roundOrdinal }
        pendingOrder = normalized
        if !hasStartedTraining {
            rosterOrder = normalized
            remaining = normalized
            return 1
        }
        return roundOrdinal + 1
    }

    /// Move one roster member by an offset using local-copy semantics.
    @discardableResult
    public mutating func moveRosterMember(from index: Int, by offset: Int) -> Int {
        guard pendingOrder.indices.contains(index) else { return roundOrdinal }
        let destination = index + offset
        guard pendingOrder.indices.contains(destination) else { return roundOrdinal }
        var copy = pendingOrder
        let item = copy.remove(at: index)
        copy.insert(item, at: destination)
        return stageOrder(copy)
    }

    /// Manual turn switch for one turn only; the normal roster returns next round.
    @discardableResult
    public mutating func switchOnce(to owner: SessionTurnOwner) -> Bool {
        guard remaining.contains(owner), !completedThisRound.contains(owner) else { return false }
        oneTimeOverride = owner
        remaining.removeAll { $0 == owner }
        remaining.insert(owner, at: 0)
        return true
    }

    /// Remove a participant from future turns only. Committed history is held by
    /// callers and never touched here.
    public mutating func removeFromFuture(_ owner: SessionTurnOwner) {
        inactive.insert(owner)
        pendingOrder.removeAll { $0 == owner }
        rosterOrder.removeAll { $0 == owner }
        remaining.removeAll { $0 == owner }
        if oneTimeOverride == owner { oneTimeOverride = nil }
        if rosterOrder.isEmpty {
            rosterOrder = [.me]
            pendingOrder = [.me]
        }
        if remaining.isEmpty && !rosterOrder.isEmpty && completedThisRound.isEmpty {
            remaining = eligibleRoster
        }
    }

    /// Advances only after a successful working set for the active participant.
    /// The one-time override is consumed once; a failed write or warm-up must
    /// not call this method, so it cannot advance the queue.
    @discardableResult
    public mutating func commitWorkingSet(by performer: SessionTurnOwner,
                                          succeeded: Bool = true) -> SessionTurnAdvance {
        guard succeeded else {
            return SessionTurnAdvance(accepted: false, restDue: false, next: activeTurn,
                                      completedRound: nil, startedRound: nil,
                                      consumedOverride: false)
        }
        guard remaining.first == performer else {
            return SessionTurnAdvance(accepted: false, restDue: false, next: activeTurn,
                                      completedRound: nil, startedRound: nil,
                                      consumedOverride: false)
        }
        hasStartedTraining = true
        completedThisRound.insert(performer)
        let consumed = oneTimeOverride == performer
        if consumed { oneTimeOverride = nil }
        remaining.removeAll { $0 == performer }
        remaining.removeAll { inactive.contains($0) || completedThisRound.contains($0) }

        if remaining.isEmpty {
            let completedRound = roundOrdinal
            let nextRound = roundOrdinal + 1
            roundOrdinal = nextRound
            rosterOrder = pendingOrder
            completedThisRound = []
            let eligible = rosterOrder.filter { !inactive.contains($0) }
            // A round wraps with rest when more work follows, or for the solo
            // next round; repeated turns across boundaries still get full rest.
            remaining = eligible
            return SessionTurnAdvance(accepted: true, restDue: true, next: remaining.first,
                                      completedRound: completedRound,
                                      startedRound: nextRound,
                                      consumedOverride: consumed)
        }
        return SessionTurnAdvance(accepted: true, restDue: false, next: remaining.first,
                                  completedRound: nil, startedRound: nil,
                                  consumedOverride: consumed)
    }

    /// Starts the next exercise/movement with a fresh queue. The caller decides
    /// whether rest is due on an exercise change; this only resets the queue.
    public mutating func startMovement(id: UUID?, restDue: Bool) -> SessionTurnAdvance {
        currentMovementID = id
        roundOrdinal = 1
        completedThisRound = []
        remaining = eligibleRoster
        oneTimeOverride = nil
        return SessionTurnAdvance(accepted: true, restDue: restDue, next: remaining.first,
                                  completedRound: nil, startedRound: 1,
                                  consumedOverride: false)
    }

    public func encode() -> Data? { try? JSONEncoder().encode(self) }

    public static func decode(_ data: Data) -> SessionTurnPlan? {
        try? JSONDecoder().decode(SessionTurnPlan.self, from: data)
    }
}
