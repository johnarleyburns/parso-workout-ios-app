import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Interval selection opened from a cardio prep screen's "Change" row.
/// Tapping a row opens full-screen details; the checkmark button chooses which
/// interval the bottom "Change" action will apply. It never starts a workout.
struct IntervalChangePickerView: View {
    let selectedID: String
    let onCommit: (String) -> Void
    let onCancel: () -> Void

    @State private var checkedID: String
    @State private var detailOption: IntervalProtocolOption?

    init(selectedID: String,
         onCommit: @escaping (String) -> Void,
         onCancel: @escaping () -> Void) {
        self.selectedID = selectedID
        self.onCommit = onCommit
        self.onCancel = onCancel
        _checkedID = State(initialValue: IntervalProtocolCatalog.option(id: selectedID).id)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(IntervalProtocolCatalog.all) { option in
                        row(option)
                        if option.id != IntervalProtocolCatalog.all.last?.id {
                            Divider().overlay(CadenceTheme.separator)
                        }
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .background(CadenceTheme.card,
                            in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                 style: .continuous))
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.top, CadenceTheme.pageTopInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Intervals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Close") { onCancel() }
                        .accessibilityIdentifier("interval.change.cancel")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CadenceBottomBar {
                    CadencePrimaryButton(title: "Change", tint: CadenceTheme.cardio) {
                        Haptics.selection()
                        onCommit(checkedID)
                    }
                    .accessibilityIdentifier("interval.change.commit")
                }
            }
            .fullScreenCover(item: $detailOption) { option in
                IntervalChangeDetailView(
                    option: option,
                    onBack: { detailOption = nil },
                    onChange: {
                        let chosen = option.id
                        detailOption = nil
                        onCommit(chosen)
                    })
            }
            .accessibilityIdentifier("interval.change.screen")
        }
    }

    private func row(_ option: IntervalProtocolOption) -> some View {
        let checked = option.id == checkedID
        return HStack(spacing: 4) {
            Button {
                Haptics.selection()
                checkedID = option.id
            } label: {
                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                    .cadenceFont(.title)
                    .foregroundStyle(checked ? CadenceTheme.cardio : CadenceTheme.textSecondary)
                    .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(checked ? "Selected \(option.title)" : "Select \(option.title)")
            .accessibilityAddTraits(checked ? .isSelected : [])
            .accessibilityIdentifier("interval.change.check.\(option.id)")

            Button {
                Haptics.selection()
                detailOption = option
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(option.title)
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Text(option.subtitle)
                            .cadenceFont(.caption)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: CadenceTheme.rowMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("interval.change.row.\(option.id)")
        }
        .padding(.horizontal, 4)
    }
}

/// Full-screen interval details opened by tapping a row in the change picker.
/// Change selects this interval, dismisses details and returns to cardio prep;
/// Back returns only to the interval list.
struct IntervalChangeDetailView: View {
    let option: IntervalProtocolOption
    let onBack: () -> Void
    let onChange: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    Text(option.subtitle)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(option.detail)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    outline
                    if !option.citationIDs.isEmpty {
                        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                            CadenceSectionHeader("The science")
                            CoachSourcesLink(citationIds: option.citationIDs,
                                             identifier: "interval.science")
                        }
                    }
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, CadenceTheme.pagePaddingCompact)
                .padding(.vertical, CadenceTheme.pageTopInset)
            }
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle(option.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                        onBack()
                    } label: {
                        Image(systemName: "chevron.left")
                            .frame(minWidth: CadenceTheme.hitTarget,
                                   minHeight: CadenceTheme.hitTarget)
                    }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("interval.change.detail.back")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CadenceBottomBar {
                    CadencePrimaryButton(title: "Change", tint: CadenceTheme.cardio) {
                        Haptics.selection()
                        onChange()
                    }
                    .accessibilityIdentifier("interval.change.detail.commit")
                }
            }
            .accessibilityIdentifier("interval.change.detail")
        }
    }

    private var outline: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CadenceSectionHeader("Outline")
            Text("Every phase, in order")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textSecondary)
            VStack(spacing: 0) {
                ForEach(option.plan.phases) { phase in
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: symbol(for: phase.kind))
                            .foregroundStyle(tint(for: phase.kind))
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        Text(phase.label)
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.textPrimary)
                        Spacer(minLength: 8)
                        Text(duration(phase.duration))
                            .cadenceFont(.bodySemibold)
                            .monospacedDigit()
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    .frame(minHeight: CadenceTheme.rowMinHeight)
                    if phase.id != option.plan.phases.last?.id {
                        Divider().padding(.leading, CadenceTheme.rowIconColumn + CadenceTheme.rowGap)
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(CadenceTheme.raisedSurface,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        }
        .cadenceCard()
        .accessibilityIdentifier("interval.info.outline")
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let rounded = Int(seconds.rounded())
        return rounded < 60 ? String(localized: "\(rounded) sec") : Format.duration(seconds)
    }

    private func symbol(for kind: IntervalPhaseKind) -> String {
        switch kind {
        case .warmup: return "figure.walk"
        case .work: return "bolt.fill"
        case .rest: return "pause.fill"
        case .cooldown: return "figure.cooldown"
        }
    }

    private func tint(for kind: IntervalPhaseKind) -> Color {
        switch kind {
        case .warmup: return CadenceTheme.warning
        case .work: return CadenceTheme.destructive
        case .rest: return CadenceTheme.accentText
        case .cooldown: return CadenceTheme.success
        }
    }
}
