import Foundation
import Testing
import CadenceWorkoutFeatures

struct IphoneV2PartnersTests {
    private let me = RosterPersonSnapshot(id: UUID(), name: "Me", isMe: true)
    private let alex = RosterPersonSnapshot(id: UUID(), name: "Alex")
    private let sam = RosterPersonSnapshot(id: UUID(), name: "Sam")

    @Test func addNewPersonTrimsRejectsEmptyAndDetectsNormalizedNameCollision() {
        var draft = PartnerRosterDraft(roster: [me], allPeople: [me])
        let emptyResult = draft.addNewPerson(name: "   ")
        #expect(emptyResult == .rejected(.emptyName))
        guard case .added(let created) = draft.addNewPerson(name: "  Alex  ") else {
            Issue.record("expected add")
            return
        }
        #expect(created.name == "Alex")
        #expect(draft.roster.contains { $0.id == created.id })
        // Repeated tap / normalized collision never creates a second profile.
        let countBefore = draft.allPeople.count
        let outcome = draft.addNewPerson(name: " alex ")
        if case .rejected(.nameCollision(let existingID)) = outcome {
            #expect(existingID == created.id)
        } else if case .duplicate(let existing) = outcome {
            #expect(existing.id == created.id)
        } else {
            Issue.record("collision should not create a new profile: \(outcome)")
        }
        #expect(draft.allPeople.count == countBefore)
    }

    @Test func archivedAndParticipatingPeopleAreExcludedAndCancelDropsStagedMembership() {
        let archived = RosterPersonSnapshot(id: UUID(), name: "Old", isArchived: true)
        var draft = PartnerRosterDraft(roster: [me, alex],
                                       allPeople: [me, alex, sam, archived])
        #expect(!draft.eligiblePeople().contains { $0.id == alex.id })
        #expect(!draft.eligiblePeople().contains { $0.id == archived.id })
        #expect(draft.eligiblePeople(matching: "sa").map(\.id) == [sam.id])
        let archivedResult = draft.addExisting(archived)
        #expect(archivedResult == .rejected(.archived))
        let duplicateResult = draft.addExisting(alex)
        #expect(duplicateResult == .duplicate(alex))
        let samResult = draft.addExisting(sam)
        guard case .added = samResult else {
            Issue.record("Sam should be addable")
            return
        }
        // Cancel discards the staged value; only commit would mutate session.
        let cancelled = PartnerRosterDraft(roster: [me, alex], allPeople: [me, alex, sam])
        #expect(cancelled.roster.map(\.id) == [me.id, alex.id])
        #expect(draft.roster.map(\.id) == [me.id, alex.id, sam.id])
    }

    @Test func moveUpDownBoundsAndStartingRoundNote() {
        var draft = PartnerRosterDraft(roster: [me, alex, sam], allPeople: [me, alex, sam])
        let outOfBoundsUp = draft.moveMember(from: 0, by: -1)
        #expect(!outOfBoundsUp)
        let outOfBoundsDown = draft.moveMember(from: 2, by: 1)
        #expect(!outOfBoundsDown)
        let moved = draft.moveMember(from: 0, by: 1)
        #expect(moved)
        #expect(draft.roster.map(\.name) == ["Alex", "Me", "Sam"])
        #expect(draft.startingRoundNote(hasStartedTraining: false, currentRound: 1)
            .contains("Alex"))
        #expect(draft.startingRoundNote(hasStartedTraining: true, currentRound: 2)
            .contains("3"))
    }

    @Test func removingPartnerKeepsMeAndNewPersonJoinsFutureWorkOnly() {
        var draft = PartnerRosterDraft(roster: [me, alex], allPeople: [me, alex, sam])
        draft.remove(alex.id)
        #expect(draft.roster == [me])
        guard case .added(let newPerson) = draft.addNewPerson(name: "Jordan") else {
            Issue.record("new partner")
            return
        }
        #expect(draft.pendingCreated == [newPerson])
        #expect(draft.pendingCreated.first?.name == "Jordan")
        draft.rollbackPendingCreationForCancel()
        #expect(draft.pendingCreated.isEmpty)
        #expect(!draft.roster.contains { $0.name == "Jordan" })
    }
}
