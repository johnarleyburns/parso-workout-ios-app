import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Roster strip under the workout header: one pill per lifter with their
/// session progress and an outline on whoever is up next (strength-flow v2 R5).
extension SessionView {

    var nextUpPerformerID: UUID? {
        nextUpTarget?.pending.performerID
    }

    var partnerRosterStrip: some View {
        let upID = nextUpPerformerID
        let upExists = nextUpTarget != nil
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(roster) { person in
                    partnerRosterPill(person, upID: upID, upExists: upExists)
                }
                Button {
                    addPartnerPresented = true
                } label: {
                    Image(systemName: "plus.circle")
                        .frame(minWidth: SetCol.tap, minHeight: SetCol.tap)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("partner.add")
                .accessibilityLabel("Add training partner")
                Button {
                    managePartnersPresented = true
                } label: {
                    Image(systemName: "gearshape")
                        .frame(minWidth: SetCol.tap, minHeight: SetCol.tap)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("partner.manage")
                .accessibilityLabel("Manage training partners")
            }
            .padding(.horizontal, 2)
        }
        .accessibilityIdentifier("session.partnerRoster")
    }

    private func partnerRosterPill(_ person: Person, upID: UUID?, upExists: Bool) -> some View {
        let progress = partnerProgress(person)
        let isUp = upExists && upID == (person.isMe ? nil : person.id)
        let tint = PartnerPalette.color(for: person, roster: roster)
        let name = person.isMe ? "Me" : person.name
        return HStack(spacing: 6) {
            performerChip(person)
            Text(name)
                .font(CadenceType.bodySemibold)
                .lineLimit(2)
            Text("\(progress.completed)/\(progress.planned)")
                .font(CadenceType.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            if isUp {
                Text("· up")
                    .font(CadenceType.captionSemibold)
                    .foregroundStyle(tint)
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(isUp ? tint.opacity(0.16) : Color(.secondarySystemBackground)))
        .overlay(Capsule().stroke(isUp ? tint : .clear, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(progress.completed) of \(progress.planned) sets\(isUp ? ", up next" : "")")
        .accessibilityIdentifier("session.partnerRoster.\(name)")
    }

    private func partnerProgress(_ person: Person) -> (completed: Int, planned: Int) {
        let performerID: UUID? = person.isMe ? nil : person.id
        var completed = 0
        var pending = 0
        for ctx in cache.state.contexts {
            completed += ctx.sets.filter {
                !$0.isWarmup && (performerID == nil
                    ? $0.isOwnerSet
                    : $0.performedBy?.personID == performerID)
            }.count
            pending += ctx.pendingSets.filter {
                $0.performerID == performerID && $0.kind != .warmup
            }.count
        }
        return (completed, completed + pending)
    }
}
