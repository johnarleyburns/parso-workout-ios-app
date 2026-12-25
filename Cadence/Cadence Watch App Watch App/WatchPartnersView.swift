import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Partners during a workout. Shown in place of the page that opened it, never as
/// a sheet: a sheet sits lower than the clock, which left its title misaligned.
struct WatchPartnersView: View {
    let model: WatchStrengthFlowModel
    var onDone: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @Environment(WatchWorkoutManager.self) private var manager
    @Query(filter: #Predicate<Person> { !$0.isMe && !$0.isArchived }, sort: \Person.name) private var people: [Person]

    var body: some View {
        WatchPartnerList(
            names: WatchPartnerDirectory.roster(
                known: manager.recentPartnerNames + people.map(\.name),
                inWorkout: model.partners.map(\.name)),
            isInWorkout: { partnerIndex($0) != nil },
            onToggle: { name in
                if let index = partnerIndex(name) {
                    model.removePartner(at: index)
                } else {
                    model.addPartner(named: name)
                }
            },
            onAdd: { model.addPartner(named: $0) },
            onDone: close)
    }

    private func partnerIndex(_ name: String) -> Int? {
        model.partners.firstIndex { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    private func close() {
        if let onDone {
            onDone()
        } else if case .partners = model.stage {
            model.goBackToHome()
        } else {
            dismiss()
        }
    }
}
