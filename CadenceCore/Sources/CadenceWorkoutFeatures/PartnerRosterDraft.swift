import CadenceCore
import Foundation

public struct RosterPersonSnapshot: Equatable, Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let isMe: Bool
    public let isArchived: Bool

    public init(id: UUID, name: String, isMe: Bool = false, isArchived: Bool = false) {
        self.id = id
        self.name = name
        self.isMe = isMe
        self.isArchived = isArchived
    }

    public var normalizedName: String {
        PartnerRosterDraft.normalize(name)
    }
}

public enum PartnerRosterDraftError: Equatable, Sendable {
    case emptyName
    case archived
    case alreadyParticipating
    case nameCollision(existingID: UUID)
}

public enum PartnerRosterDraftOutcome: Equatable, Sendable {
    case added(RosterPersonSnapshot)
    case duplicate(RosterPersonSnapshot)
    case rejected(PartnerRosterDraftError)
}

/// Staged partner roster changes. Nothing mutates the session until `commit`;
/// cancel simply discards this value. Participant identity is always a UUID and
/// normalized names are used only for collision detection, never as keys.
public struct PartnerRosterDraft: Equatable, Sendable {
    public private(set) var roster: [RosterPersonSnapshot]
    public private(set) var allPeople: [RosterPersonSnapshot]
    public private(set) var pendingCreated: [RosterPersonSnapshot] = []
    public private(set) var isFirstEligibleTurnExplained = false

    public init(roster: [RosterPersonSnapshot], allPeople: [RosterPersonSnapshot]) {
        self.roster = roster.filter { !$0.isArchived }
        self.allPeople = allPeople.filter { !$0.isArchived }
    }

    public static func normalize(_ name: String) -> String {
        name.split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .lowercased()
    }

    public var recentPartners: [RosterPersonSnapshot] {
        allPeople.filter { person in
            !person.isMe && !person.isArchived && !roster.contains { $0.id == person.id }
        }
        .prefix(3)
        .map { $0 }
    }

    public func eligiblePeople(matching query: String = "") -> [RosterPersonSnapshot] {
        let normalizedQuery = Self.normalize(query)
        return allPeople.filter { person in
            guard !person.isMe, !person.isArchived,
                  !roster.contains(where: { $0.id == person.id }) else { return false }
            return normalizedQuery.isEmpty || person.normalizedName.contains(normalizedQuery)
        }
    }

    /// Stages an existing person. Adding someone already in the roster is a
    /// no-op duplicate; archived people are rejected.
    @discardableResult
    public mutating func addExisting(_ person: RosterPersonSnapshot) -> PartnerRosterDraftOutcome {
        if let current = roster.first(where: { $0.id == person.id }) ?? allPeople.first(where: { $0.id == person.id }) {
            if current.isArchived { return .rejected(.archived) }
            if roster.contains(where: { $0.id == person.id }) { return .duplicate(current) }
        }
        guard !person.isArchived else { return .rejected(.archived) }
        guard !roster.contains(where: { $0.id == person.id }) else { return .duplicate(person) }
        roster.append(person)
        if !allPeople.contains(where: { $0.id == person.id }) { allPeople.append(person) }
        return .added(person)
    }

    /// Trims whitespace, rejects empty names, offers an existing profile for a
    /// normalized collision, and stages exactly one new local person otherwise.
    @discardableResult
    public mutating func addNewPerson(name: String, id: UUID = UUID()) -> PartnerRosterDraftOutcome {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .rejected(.emptyName) }
        let normalized = Self.normalize(trimmed)
        if let collision = allPeople.first(where: { !$0.isMe && $0.normalizedName == normalized }) {
            if collision.isArchived { return .rejected(.archived) }
            if roster.contains(where: { $0.id == collision.id }) { return .duplicate(collision) }
            return .rejected(.nameCollision(existingID: collision.id))
        }
        let created = RosterPersonSnapshot(id: id, name: trimmed)
        roster.append(created)
        allPeople.append(created)
        pendingCreated.append(created)
        return .added(created)
    }

    @discardableResult
    public mutating func moveMember(from index: Int, by offset: Int) -> Bool {
        let destination = index + offset
        guard roster.indices.contains(index), roster.indices.contains(destination) else { return false }
        let item = roster.remove(at: index)
        roster.insert(item, at: destination)
        return true
    }

    public mutating func remove(_ id: UUID) {
        roster.removeAll { $0.id == id }
    }

    public mutating func markFirstTurnExplained() {
        isFirstEligibleTurnExplained = true
    }

    /// Cancel path for uncommitted new-person creation. Existing roster entries
    /// and committed history are untouched.
    public mutating func rollbackPendingCreationForCancel() {
        for person in pendingCreated {
            roster.removeAll { $0.id == person.id }
            allPeople.removeAll { $0.id == person.id }
        }
        pendingCreated = []
    }

    /// Exact starting-round note shown before confirmation. Before any working
    /// set, Done makes the first eligible ordered person active immediately;
    /// after training starts, reordering takes effect at the next boundary.
    public func startingRoundNote(hasStartedTraining: Bool,
                                  currentRound: Int) -> String {
        let first = roster.first(where: { !$0.isMe }) ?? roster.first
        let name = first?.isMe == true ? String(localized: "You") : (first?.name ?? "")
        if !hasStartedTraining {
            return String(localized: "\(name) starts round 1.")
        }
        return String(localized: "New order starts round \(currentRound + 1).")
    }
}
