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
    @State private var isReordering = false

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
                    ForEach(Array(performers.enumerated()), id: \.element.id) { entry in
                        let offset = entry.offset
                        let option = entry.element
                        performerRow(option, offset: offset, count: performers.count)
                            .listRowBackground(RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(option.index == model.currentPerformerIndex ? WatchTone.accentSoft : WatchTone.surface))
                        .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                        .accessibilityIdentifier("watchPerformer.\(option.name)")
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            if option.index > 0 {
                                Button(role: .destructive) {
                                    WatchHaptics.delete()
                                    model.removePartner(at: option.index - 1)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                        }
                    }
                    if performers.count > 1 {
                        Button {
                            WatchHaptics.tap()
                            isReordering.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.arrow.down")
                                WatchConceptLabelText(text: isReordering ? "Done reordering" : "Reorder")
                            }
                            .foregroundStyle(WatchTone.accent)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("watchPartners.reorder")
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
                Button("Done") {
                    WatchHaptics.tap()
                    close()
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: 4, bottom: 4, trailing: 4))
                .accessibilityIdentifier("watchPartners.done")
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
    }

    @ViewBuilder
    private func performerRow(_ option: WatchPerformerOption, offset: Int, count: Int) -> some View {
        let isCurrent = option.index == model.currentPerformerIndex
        let content = HStack(spacing: 6) {
            Text("\(offset + 1)")
                .font(WatchType.caption.monospacedDigit())
                .foregroundStyle(WatchTone.secondary)
            Text(option.name)
                .font(isCurrent ? WatchType.bodySemibold : WatchType.bodyBold)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if isReordering {
                Button {
                    WatchHaptics.tap()
                    model.movePerformerAtRotationOffset(offset, by: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .frame(minWidth: 32, minHeight: 36)
                }
                .buttonStyle(.plain)
                .disabled(offset == 0)
                .opacity(offset == 0 ? 0.3 : 1)
                .accessibilityLabel(Text("Move up"))
                .accessibilityIdentifier("watchPerformer.\(option.name).up")
                Button {
                    WatchHaptics.tap()
                    model.movePerformerAtRotationOffset(offset, by: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .frame(minWidth: 32, minHeight: 36)
                }
                .buttonStyle(.plain)
                .disabled(offset == count - 1)
                .opacity(offset == count - 1 ? 0.3 : 1)
                .accessibilityLabel(Text("Move down"))
                .accessibilityIdentifier("watchPerformer.\(option.name).down")
            } else if isCurrent {
                Text("Lifting").font(WatchType.captionSemibold).foregroundStyle(WatchTone.accent)
            } else if option.index == nextPerformerIndex {
                Text("Next").font(WatchType.caption).foregroundStyle(WatchTone.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        if isReordering {
            content
        } else {
            Button {
                WatchHaptics.tap()
                model.selectPerformer(at: option.index)
                close()
            } label: {
                content
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Makes this person the current lifter"))
        }
    }

    /// Performer roster in the user's rotation order (stable identity indexes).
    private var orderedPerformers: [WatchPerformerOption] {
        model.performerOptionsInRotationOrder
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
        model.nextPerformerIndex(after: model.currentPerformerIndex) ?? 0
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
