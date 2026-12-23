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

struct WatchPreviewPartnerPicker: View {
    @Binding var setup: WatchStrengthPreviewSetup
    @Environment(WatchWorkoutManager.self) private var manager
    @Query(filter: #Predicate<Person> { !$0.isMe && !$0.isArchived }, sort: \Person.name) private var people: [Person]
    @State private var newPartner = ""
    @Environment(\.dismiss) private var dismiss

    private var selectedPartners: [String] { setup.normalizedPartnerNames }

    var body: some View {
        List {
            Button {
                WatchHaptics.tap()
                setup.partnerNames = []
                setup.startingLifterName = nil
            } label: {
                HStack(spacing: 4) {
                    Text("No partner")
                    Spacer()
                    if selectedPartners.isEmpty {
                        Image(systemName: "checkmark").foregroundStyle(WatchTone.accent)
                    } else {
                        Image(systemName: "chevron.right")
                            .watchCaptionSemibold()
                            .foregroundStyle(WatchTone.secondary)
                    }
                }
            }
            .buttonStyle(WatchMenuCardButtonStyle(
                fill: selectedPartners.isEmpty ? WatchTone.accentSoft : WatchTone.surface,
                foreground: selectedPartners.isEmpty ? WatchTone.accent : WatchTone.primary))
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
            .accessibilityIdentifier("watchStrength.partner.none")

            ForEach(setup.partnerOptions(recentNames: manager.recentPartnerNames + people.map(\.name)), id: \.self) { name in
                let selected = selectedPartners.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
                Button {
                    WatchHaptics.tap()
                    setup.togglePartner(name)
                } label: {
                    HStack(spacing: 4) {
                        Text(name)
                        Spacer()
                        if selected {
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
                    fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                    foreground: selected ? WatchTone.accent : WatchTone.primary))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchStrength.partner.\(name)")
            }

            if !selectedPartners.isEmpty {
                Section("Starts first") {
                    startRow(title: "Me", isSelected: setup.normalizedStartingLifterName == nil,
                             identifier: "watchStrength.partner.first.me") {
                        setup.startingLifterName = nil
                    }
                    ForEach(Array(selectedPartners.enumerated()), id: \.element) { entry in
                        let offset = entry.offset
                        let name = entry.element
                        startRow(title: name,
                                 isSelected: setup.normalizedStartingLifterName?.caseInsensitiveCompare(name) == .orderedSame,
                                 identifier: "watchStrength.partner.first.\(name)") {
                            setup.startingLifterName = name
                        }
                        .swipeActions(edge: .trailing) {
                            Button {
                                WatchHaptics.tap()
                                setup.reorderPartner(name, by: -1)
                            } label: {
                                Label("Move up", systemImage: "chevron.up")
                            }
                            .disabled(offset == 0)
                        }
                    }
                }
            }

            Section {
                TextField("Add partner", text: $newPartner)
                    .onSubmit { addPartner() }
                    .accessibilityIdentifier("watchStrength.preview.addPartner")
            }
            Button("Done") {
                WatchHaptics.tap()
                dismiss()
            }
            .buttonStyle(WatchPillStyle(kind: .secondary))
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 4, bottom: 4, trailing: 4))
            .accessibilityIdentifier("watchStrength.partner.done")
        }
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Partners")
    }

    private func startRow(title: String, isSelected: Bool, identifier: String,
                          action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            HStack {
                Text(title)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark").foregroundStyle(WatchTone.accent)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(WatchMenuCardButtonStyle(
            fill: isSelected ? WatchTone.accentSoft : WatchTone.surface,
            foreground: isSelected ? WatchTone.accent : WatchTone.primary))
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
        .accessibilityIdentifier(identifier)
    }

    private func addPartner() {
        let trimmed = newPartner.trimmingCharacters(in: .whitespacesAndNewlines)
        newPartner = ""
        guard !trimmed.isEmpty else { return }
        WatchHaptics.tap()
        if !setup.normalizedPartnerNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            setup.partnerNames = WatchCustomStrengthDefaults.unique(setup.partnerNames + [trimmed])
        }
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
