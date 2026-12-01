import SwiftUI
import CadenceCore
import CadenceFeatures

/// Stable colours for training partners. The slot comes from the pure
/// `PerformerPalette` (sorted IDs), so a partner keeps the same colour across
/// launches and roster reorders.
enum PartnerPalette {
    static let colors: [Color] = [.purple, .teal, .pink, .indigo, .orange, .mint]

    static func color(for partnerID: UUID?, among partnerIDs: [UUID]) -> Color {
        guard let partnerID else { return CadenceTheme.accent }
        return colors[PerformerPalette.slot(for: partnerID, among: partnerIDs)]
    }

    static func color(for person: Person?, roster: [Person]) -> Color {
        guard let person, !person.isMe else { return CadenceTheme.accent }
        let ids = roster.compactMap { $0.isMe ? nil : $0.id }
        return color(for: person.id, among: ids)
    }
}
