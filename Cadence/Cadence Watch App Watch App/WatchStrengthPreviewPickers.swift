import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchPreviewRepPicker: View {
    @Binding var reps: [Int]
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            ForEach(WatchRepPattern.popular) { pattern in
                Button {
                    reps = pattern.reps
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Text(pattern.title)
                        Spacer(minLength: 4)
                        if pattern.reps == reps {
                            Image(systemName: "checkmark").foregroundStyle(WatchTone.accent)
                        } else {
                            Image(systemName: "chevron.right")
                                .watchCaptionSemibold()
                                .foregroundStyle(WatchTone.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(WatchMenuCardButtonStyle(
                    fill: pattern.reps == reps ? WatchTone.accentSoft : WatchTone.surface,
                    foreground: pattern.reps == reps ? WatchTone.accent : WatchTone.primary))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.repPattern.\(pattern.id)")
            }
            WatchBackButton { dismiss() }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.repScheme.dismiss")
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Rep scheme")
    }
}

/// Partners before the workout starts: the same screen as during it.
struct WatchPreviewPartnerPicker: View {
    @Binding var setup: WatchStrengthPreviewSetup
    @Environment(WatchWorkoutManager.self) private var manager
    @Query(filter: #Predicate<Person> { !$0.isMe && !$0.isArchived }, sort: \Person.name) private var people: [Person]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        WatchPartnerList(
            names: WatchPartnerDirectory.roster(
                known: manager.recentPartnerNames + people.map(\.name) + added,
                inWorkout: setup.normalizedPartnerNames),
            isInWorkout: isSelected,
            onToggle: { setup.togglePartner($0) },
            onAdd: { name in
                added.append(name)
                if !isSelected(name) { setup.togglePartner(name) }
            },
            onDone: { dismiss() })
    }

    /// Kept so a name added here and then unchecked stays on the list.
    @State private var added: [String] = []

    private func isSelected(_ name: String) -> Bool {
        setup.normalizedPartnerNames.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }
}

struct WatchPreviewRestPicker: View {
    @Binding var seconds: Int
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        List {
            ForEach([30, 60, 90, 120, 180], id: \.self) { value in
                Button {
                    seconds = value
                    dismiss()
                } label: {
                    HStack(spacing: 4) {
                        Text(WatchStrengthPreviewDefaults.restText(value))
                        Spacer(minLength: 4)
                        if value == seconds {
                            Image(systemName: "checkmark").foregroundStyle(WatchTone.accent)
                        } else {
                            Image(systemName: "chevron.right")
                                .watchCaptionSemibold()
                                .foregroundStyle(WatchTone.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(WatchMenuCardButtonStyle(
                    fill: value == seconds ? WatchTone.accentSoft : WatchTone.surface,
                    foreground: value == seconds ? WatchTone.accent : WatchTone.primary))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.rest.\(value)")
            }
            WatchBackButton { dismiss() }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.restPicker.dismiss")
        }
        .listStyle(.plain)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Rest")
    }
}
