import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 C2 — partners as an ordered rotation: who's lifting, who's next; tap to make
/// someone current. Rotation advances automatically after each logged set (D-W3).
struct WatchPartnersView: View {
    let model: WatchStrengthFlowModel
    @Environment(\.dismiss) private var dismiss
    @Environment(WatchWorkoutManager.self) private var manager
    @Query(filter: #Predicate<Person> { !$0.isMe && !$0.isArchived }, sort: \Person.name) private var people: [Person]
    @State private var newPartner = ""

    var body: some View {
        let performers = orderedPerformers
        List {
            Section("Partners") {
                if model.performerOptions.isEmpty {
                    Text("No partner selected")
                        .font(WatchType.body)
                        .foregroundStyle(WatchTone.secondary)
                        .accessibilityIdentifier("watchPartners.empty")
                } else {
                    ForEach(performers) { option in
                        Button {
                            WatchHaptics.tap()
                            model.selectPerformer(at: option.index)
                            close()
                        } label: {
                            HStack(spacing: 6) {
                                Text("\(option.index + 1)").font(WatchType.caption.monospacedDigit()).foregroundStyle(WatchTone.secondary)
                                Text(option.name)
                                    .font(option.index == model.currentPerformerIndex ? WatchType.bodySemibold : WatchType.body)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 4)
                                if option.index == model.currentPerformerIndex {
                                    Text("Lifting").font(WatchType.captionSemibold).foregroundStyle(WatchTone.accent)
                                } else if option.index == nextPerformerIndex {
                                    Text("Next").font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(option.index == model.currentPerformerIndex ? WatchTone.accentSoft : WatchTone.surface))
                        .accessibilityIdentifier("watchPerformer.\(option.name)")
                    }
                    .onDelete { offsets in
                        WatchHaptics.delete()
                        // Index 0 is the device owner; partners start at 1.
                        for offset in offsets where offset < performers.count {
                            let option = performers[offset]
                            if option.index > 0 { model.removePartner(at: option.index - 1) }
                        }
                    }
                }
            }
            Section("From your iPhone") {
                if phonePartnerNames.isEmpty {
                    Text("No partners on your iPhone yet.")
                        .font(WatchType.body)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("watchPartners.phone.empty")
                } else {
                    ForEach(phonePartnerNames, id: \.self) { name in
                        Button {
                            togglePartner(name)
                        } label: {
                            HStack {
                                Text(name).font(WatchType.body)
                                Spacer()
                                if isPartnerSelected(name) {
                                    Image(systemName: "checkmark")
                                        .font(WatchType.captionBold)
                                        .foregroundStyle(WatchTone.accent)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("watchPartners.phone.\(name)")
                        .accessibilityValue(isPartnerSelected(name) ? "Checked" : "Not checked")
                        .accessibilityHint("Adds or removes this partner from today's rotation")
                    }
                }
            }

            Section {
                TextField("Add partner", text: $newPartner)
                    .onSubmit {
                        addPartner(newPartner)
                    }
                    .accessibilityIdentifier("watchPartners.add")

                // Everyone the user has trained with before, immediately
                // available without typing. Already-active partners are omitted.
                ForEach(addablePartnerNames, id: \.self) { name in
                    Button {
                        addPartner(name)
                    } label: {
                        Label(name, systemImage: "plus.circle")
                    }
                    .accessibilityIdentifier("watchPartners.previous.\(name)")
                }
            } header: {
                Text("Add partner")
            }
        }
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Partners")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Done") {
                    WatchHaptics.tap()
                    close()
                }
                .accessibilityIdentifier("watchPartners.done")
            }
        }
    }

    /// Current lifter first, then the rotation order continues from them.
    private var orderedPerformers: [WatchPerformerOption] {
        let options = model.performerOptions
        guard options.count > 1,
              let current = options.firstIndex(where: { $0.index == model.currentPerformerIndex }),
              current > 0 else { return options }
        return Array(options[current...]) + Array(options[..<current])
    }

    /// The phone's active training partners are synced in the Watch settings
    /// payload, with the Watch's own Person rows as a local fallback. This is
    /// what lets Watch > Partners default to the same roster as the iPhone.
    private var phonePartnerNames: [String] {
        WatchPartnerDirectory.addable(allNames: manager.recentPartnerNames + people.map(\.name),
                                      currentNames: [])
    }

    private func isPartnerSelected(_ name: String) -> Bool {
        model.performerOptions.contains {
            $0.index > 0 && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }
    }

    private func togglePartner(_ name: String) {
        WatchHaptics.tap()
        if let option = model.performerOptions.first(where: {
            $0.index > 0 && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }) {
            model.removePartner(at: option.index - 1)
        } else {
            model.addPartner(named: name)
        }
    }

    private var addablePartnerNames: [String] {
        WatchPartnerDirectory.addable(allNames: people.map(\.name),
                                      currentNames: model.performerOptions.map(\.name))
    }

    private var nextPerformerIndex: Int {
        guard !model.performerOptions.isEmpty else { return 0 }
        return (model.currentPerformerIndex + 1) % model.performerOptions.count
    }

    private func addPartner(_ rawName: String) {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        newPartner = ""
        guard !name.isEmpty else { return }
        WatchHaptics.tap()
        model.addPartner(named: name)
    }

    private func close() {
        // The workout pager can also route here via model.stage; leave through
        // the flow in that case so the user lands back on the plan, never stuck.
        if case .partners = model.stage {
            model.goBackToHome()
        } else {
            dismiss()
        }
    }
}
