import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The Steady state / Intervals segmented choice shown on every cardio setup surface
/// (SPEC §4.8). Choosing Intervals opens the existing interval setup flow
/// (Intervals → protocols / Boxing / Custom).
struct CardioModeSelectionView: View {
    @Binding var mode: CardioTrainingMode
    @Binding var interval: CardioIntervalSelection
    @Environment(AppSettings.self) private var settings
    @State private var showingPicker = false

    var body: some View {
        CardioModeSelectionContent(mode: $mode, interval: $interval,
                                   showingPicker: $showingPicker)
            .onAppear {
                interval = settings.cardioIntervalSelection
            }
            .sheet(isPresented: $showingPicker) {
                IntervalChangePickerView(
                    selectedID: interval.protocolID,
                    onCommit: { id in
                        interval.select(id)
                        settings.lastIntervalProtocolID = interval.protocolID
                        showingPicker = false
                    },
                    onCancel: { showingPicker = false })
            }
    }
}

struct CardioModeSelectionContent: View {
    @Binding var mode: CardioTrainingMode
    @Binding var interval: CardioIntervalSelection
    @Binding var showingPicker: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CardioSegmentedChoice(
                options: [.init(value: CardioTrainingMode.steady, title: "Steady state",
                                identifier: "cardio.mode.steady"),
                          .init(value: .intervals, title: "Intervals", identifier: "cardio.mode.intervals")],
                selection: $mode, identifier: "cardio.mode")

            if mode == .intervals {
                Button {
                    Haptics.selection()
                    showingPicker = true
                } label: {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: "timer")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(width: CadenceTheme.rowIconColumn)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(interval.title)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(interval.subtitle)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .cadenceFont(.captionSemibold)
                            .foregroundStyle(CadenceTheme.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, CadenceTheme.cardInset)
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                    .background(CadenceTheme.card,
                                in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                     style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("cardio.interval.change")
                .accessibilityLabel("Change interval, currently \(interval.title), \(interval.subtitle)")
            }
        }
    }
}

/// Compact version for screens laid out with a plain VStack rather than a Form
/// (the pre-workout HR gate, swim, and the Watch-sized setup). It owns the
/// interval setup sheet so every entry point persists the same last-used interval.
struct CardioModeCompactPicker: View {
    @Binding var mode: CardioTrainingMode
    @Binding var interval: CardioIntervalSelection
    @Environment(AppSettings.self) private var settings
    @State private var showingPicker = false

    var body: some View {
        CardioModeSelectionContent(mode: $mode, interval: $interval,
                                   showingPicker: $showingPicker)
            .onAppear {
                interval = settings.cardioIntervalSelection
            }
            .sheet(isPresented: $showingPicker) {
                IntervalChangePickerView(
                    selectedID: interval.protocolID,
                    onCommit: { id in
                        interval.select(id)
                        settings.lastIntervalProtocolID = interval.protocolID
                        showingPicker = false
                    },
                    onCancel: { showingPicker = false })
            }
    }
}

/// All documented interval protocols, with a single tap selecting one and
/// closing the sheet. The info button opens the detailed outline and science.
struct IntervalPickerView: View {
    let selectedID: String
    let onSelect: (String) -> Void
    let onClose: () -> Void

    @State private var infoOption: IntervalProtocolOption?

    var body: some View {
        NavigationStack {
            List(IntervalProtocolCatalog.all) { option in
                let selected = option.id == selectedID
                HStack(spacing: CadenceTheme.rowGap) {
                    Button {
                        onSelect(option.id)
                    } label: {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            Text(option.title)
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(option.subtitle)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("interval.preset.\(option.id)")
                    .accessibilityAddTraits(selected ? .isSelected : [])

                    Button {
                        infoOption = option
                    } label: {
                        Image(systemName: "info.circle")
                            .cadenceFont(.body)
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(width: CadenceTheme.hitTarget, height: CadenceTheme.hitTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("About \(option.title)")

                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? CadenceTheme.accentText : CadenceTheme.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 4)
                .padding(.horizontal, selected ? 12 : 0)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(CadenceTheme.accent.opacity(0.12))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Choose interval")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { onClose() }
                }
            }
            .sheet(item: $infoOption) { option in
                IntervalInfoView(option: option)
            }
        }
    }
}
