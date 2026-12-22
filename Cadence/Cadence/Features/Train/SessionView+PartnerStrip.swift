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

    /// Ordered outstanding rows across the workout. The first row is the set
    /// being lifted now; the second is the performer who lifts next. The
    /// render model interleaves rows per performer, so this is the same order
    /// the quick-log path consumes.
    private var orderedPendingTargets: [(ctx: SessionRenderModel.ExerciseContext,
                                        pending: SessionRenderModel.PendingSetDisplay)] {
        var targets: [(SessionRenderModel.ExerciseContext, SessionRenderModel.PendingSetDisplay)] = []
        for ctx in cache.state.contexts {
            if !ctx.pendingSets.isEmpty {
                for pending in ctx.pendingSets { targets.append((ctx, pending)) }
            } else if let reps = ctx.pendingReps.first {
                let index = ctx.sets.filter { !$0.isWarmup }.count
                targets.append((ctx, SessionRenderModel.PendingSetDisplay(
                    performerID: nil, performerName: "Me", setIndex: index,
                    targetReps: reps, targetWeightKg: nil)))
            }
        }
        return targets
    }

    private func partnerTurnName(_ performerID: UUID?, fallback: String? = nil) -> String {
        if let entry = rosterEntries.first(where: { $0.personID == performerID }) {
            return entry.name
        }
        if let fallback, !fallback.isEmpty { return fallback }
        return performerID == nil ? "Me" : String(localized: "Partner")
    }

    /// The performer whose set is active now (the first outstanding row, or
    /// the ghost row once planned rows are done).
    var partnerCurrentTurn: (id: UUID?, name: String)? {
        guard hasPartners, let target = nextUpTarget else { return nil }
        let id = target.pending.performerID
        return (id, partnerTurnName(id, fallback: target.pending.performerName))
    }

    /// The performer who lifts after the current one. Uses the actual next
    /// interleaved pending row, then the configured roster rotation when only
    /// the current row remains.
    var partnerNextTurn: (id: UUID?, name: String)? {
        guard hasPartners else { return nil }
        let ordered = orderedPendingTargets
        if ordered.count > 1 {
            let next = ordered[1].pending
            return (next.performerID, partnerTurnName(next.performerID,
                                                      fallback: next.performerName))
        }
        guard let current = partnerCurrentTurn else { return nil }
        let order: [UUID?] = rosterEntries.map { $0.isMe ? nil : $0.personID }
        guard order.count > 1, let index = order.firstIndex(of: current.id) else { return nil }
        let nextID = order[(index + 1) % order.count]
        return (nextID, partnerTurnName(nextID))
    }

    /// Visible partner status above the strength set/rest card. This is the
    /// single place the phone focus flow answers "who lifts now" and "who
    /// lifts next"; it must never hide behind the legacy header banner.
    var partnerFocusTurnBanner: some View {
        let current = partnerCurrentTurn
        let next = partnerNextTurn
        let ids = rosterEntries.compactMap { $0.isMe ? nil : $0.personID }
        return VStack(alignment: .leading, spacing: 8) {
            partnerRosterStrip
            if current != nil || next != nil {
                HStack(spacing: 8) {
                    if let current {
                        partnerTurnChip(label: String(localized: "Lifting now"), name: current.name,
                                        id: current.id, ids: ids,
                                        identifier: "session.partner.current")
                    }
                    if let next {
                        partnerTurnChip(label: String(localized: "Up next"), name: next.name,
                                        id: next.id, ids: ids,
                                        identifier: "session.partner.next")
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.partnerFocusBanner")
    }

    private func partnerTurnChip(label: String, name: String,
                                 id: UUID?, ids: [UUID], identifier: String) -> some View {
        let tint = PartnerPalette.color(for: id, among: ids)
        return HStack(spacing: 5) {
            Text(verbatim: label)
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text(verbatim: name)
                .cadenceFont(.bodySemibold)
                .foregroundStyle(CadenceTheme.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 32)
        .background(tint.opacity(0.16), in: Capsule())
        .overlay(Capsule().strokeBorder(tint.opacity(0.6), lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(label): \(name)"))
        .accessibilityIdentifier(identifier)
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
                .cadenceFont(.bodySemibold)
                .lineLimit(2)
            Text("\(progress.completed)/\(progress.planned)")
                .cadenceFont(.captionMonospaced)
                .foregroundStyle(CadenceTheme.textSecondary)
            if isUp {
                Text("Lifting now")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(tint)
                    .accessibilityIdentifier("session.partnerRoster.liftingNow.\(name)")
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(isUp ? tint.opacity(0.16) : Color(.secondarySystemBackground)))
        .overlay(Capsule().stroke(isUp ? tint : .clear, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(progress.completed) of \(progress.planned) sets\(isUp ? ", lifting now" : "")")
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
