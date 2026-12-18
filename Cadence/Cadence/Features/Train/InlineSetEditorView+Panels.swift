import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// History, partner entry and effort moved out of the set-entry body into the
/// header overflow menu; these are the sheet contents.
extension InlineSetEditorView {
    var previousValuesSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
            if let lastTime = historyLastTimeText {
                Text("Last time: \(lastTime)")
                    .accessibilityIdentifier("setEditor.previousValues")
            } else {
                Text("No previous history for \(selectedPerformerName)")
                    .accessibilityIdentifier("setEditor.previousValues")
            }
            if let lastSet = selectedDefault?.lastSetThisSession {
                Text("Last set today: \(lastSet)")
                    .accessibilityIdentifier("setEditor.previousSet")
            }
        }
        .cadenceFont(.caption)
        .foregroundStyle(CadenceTheme.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var effortInlineSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            Text(verbatim: draft.effortMode == .rir ? String(localized: "RIR") : String(localized: "RPE"))
                .cadenceFont(.bodySemibold)
            HStack(spacing: 12) {
                adjustmentButton("−") { adjustEffort(by: -1) }
                    .accessibilityLabel("Decrease effort")
                    .accessibilityIdentifier("setEditor.effort.minus")
                Text(effortValueText)
                    .scaledSystemFont(32, relativeTo: .title2, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier("setEditor.effort.value")
                    .accessibilityLabel(effortAccessibilityText)
                adjustmentButton("+") { adjustEffort(by: 1) }
                    .accessibilityLabel("Increase effort")
                    .accessibilityIdentifier("setEditor.effort.plus")
            }
        }
        .cadenceCard()
    }

    var setProgressRing: some View {
        let progress = config.setTotal > 0
            ? min(1, max(0, Double(config.setNumber) / Double(config.setTotal)))
            : 0
        return ZStack {
            Circle().stroke(CadenceTheme.accent.opacity(0.22), lineWidth: 3)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(CadenceTheme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 20, height: 20)
        .accessibilityHidden(true)
    }

    func adjustmentButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .cadenceFont(.title)
            .buttonStyle(CadenceSecondaryButtonStyle())
            .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.actionMinHeight)
            .contentShape(Rectangle())
    }

    var selectedDefault: InlineEditorConfig.PerformerDefault? {
        config.performerDefaults.first { $0.performerID == performerID }
    }

    /// Per-selected-performer history: prior-session sets on this movement
    /// ("Last time") and the most recent set logged today ("Last set today").
    /// Decision D8: an explicit "No previous history for <name>" line satisfies
    /// "always show (if any)" and is assertable in the smoke test.
    var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("History").cadenceFont(.bodySemibold)
                Spacer()
                Button(showHistory ? "Hide History" : "Show History") {
                    withAnimation(.snappy(duration: 0.2)) { showHistory.toggle() }
                    Haptics.selection()
                }
                .cadenceFont(.bodySemibold)
                .buttonStyle(.plain)
                .foregroundStyle(CadenceTheme.accentText)
                .accessibilityIdentifier("setEditor.history.toggle")
            }
            if showHistory {
                if let lastTime = historyLastTimeText {
                    Text("Last time: \(lastTime)")
                        .accessibilityIdentifier("setEditor.history.lastTime")
                } else {
                    Text("No previous history for \(selectedPerformerName)")
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("setEditor.history.noHistory")
                }
                if let lastSet = selectedDefault?.lastSetThisSession {
                    Text("Last set today: \(lastSet)")
                        .accessibilityIdentifier("setEditor.history.lastSet")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cadenceCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("setEditor.history")
    }

    /// In a partner session the first thing the user needs is whose set this
    /// is. The question is its own line; the menu below shows only the selected
    /// lifter and Change, so the label never has to share the button's width.
    var performerTopSelector: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Who did this set?")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Menu {
                Button("Me") { performerID = nil }
                ForEach(config.roster.filter { !$0.isMe && $0.personID != nil }) { person in
                    Button(person.name) { performerID = person.personID }
                }
                if let onAddPartner {
                    Divider()
                    Button("Add Partner…") { onAddPartner() }
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: performerID == nil ? "person.fill" : "person.2.fill")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .frame(width: 32, height: 32)
                        .background(.tint.opacity(0.12), in: Circle())
                    Text(selectedPerformerName)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("Change")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                    Image(systemName: "chevron.up.chevron.down")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
                .background(CadenceTheme.raisedSurface, in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius))
                .contentShape(Rectangle())
            }
            .cadenceStableMenu()
            .buttonStyle(.plain)
            .accessibilityLabel("Performer, \(selectedPerformerName)")
            .accessibilityHint("Changes who this set is for")
            .accessibilityIdentifier("setEditor.performer.top")
        }
    }

    var detents: Set<PresentationDetent> {
        config.hasPartners
            ? [.custom(SetEditorPartnerSheetDetent.self)]
            : [.custom(SetEditorSheetDetent.self)]
    }


    var selectedPerformerName: String {
        guard let performerID else { return "Me" }
        return config.roster.first(where: { $0.personID == performerID })?.name ?? String(localized: "Partner")
    }

    var historyLastTimeText: String? {
        if let text = selectedDefault?.lastTimeText { return text }
        // The owner's card history is the page's source of truth. Use it when
        // the per-performer default is missing rather than showing a false
        // "No previous history".
        return performerID == nil ? config.lastTimeText : nil
    }

    var performerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Menu {
                Button("Me") { performerID = nil }
                ForEach(config.roster.filter { !$0.isMe && $0.personID != nil }) { person in
                    Button(person.name) { performerID = person.personID }
                }
                if let onAddPartner {
                    Divider()
                    Button("Add Partner…") { onAddPartner() }
                }
            } label: {
                HStack {
                    Image(systemName: performerID == nil ? "person.fill" : "person.2.fill")
                    Text(selectedPerformerName).fontWeight(.semibold)
                    Spacer()
                    Text("Change").foregroundStyle(CadenceTheme.accentText)
                    Image(systemName: "chevron.up.chevron.down").cadenceFont(.caption)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .cadenceStableMenu()
            .buttonStyle(.bordered)
            .accessibilityLabel("Performer, \(selectedPerformerName)")
            .accessibilityIdentifier("setEditor.performer")
        }
        .cadenceCard()
    }
    var effortSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Effort").cadenceFont(.bodySemibold)
            HStack(spacing: 0) {
                ForEach(WatchEffortMode.allCases) { mode in
                    Button(mode.displayName) { draft.selectMode(mode); onEffortMode(mode); Haptics.selection() }
                        .cadenceFont(.bodySemibold).frame(maxWidth: .infinity, minHeight: 48)
                        .background(draft.effortMode == mode ? Color.green.opacity(0.22) : .clear)
                        .accessibilityIdentifier("setEditor.effort.\(mode.rawValue)")
                        .accessibilityAddTraits(draft.effortMode == mode ? .isSelected : [])
                }
            }.background(.background, in: RoundedRectangle(cornerRadius: 10)).clipShape(RoundedRectangle(cornerRadius: 10))
            Text(effortAccessibilityText)
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
        }
        .cadenceCard()
    }
    func adjustEffort(by delta: Double) {
        draft.adjustEffort(by: delta)
        Haptics.selection()
    }
    @ViewBuilder
    func setEditorSheet<Content: View>(title: String,
                                               @ViewBuilder content: () -> Content) -> some View {
        NavigationStack {
            ScrollView {
                content()
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") {
                        historyPresented = false
                        partnersPresented = false
                        effortPresented = false
                    }
                }
            }
        }
    }


}
