import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The Steady State / Intervals choice shown on every cardio setup surface,
/// with the selected interval and its Change action. Place it inside a Form or
/// List section; `CardioModeSelectionContent` is the same content for custom
/// layouts such as the Watch-sized swim setup.
struct CardioModeSelectionView: View {
    @Binding var mode: CardioTrainingMode
    @Binding var interval: CardioIntervalSelection
    @Environment(AppSettings.self) private var settings
    @State private var showingPicker = false

    var body: some View {
        Section {
            CardioModeSelectionContent(mode: $mode, interval: $interval,
                                       showingPicker: $showingPicker)
        } header: {
            Text("Workout style")
        } footer: {
            Text(mode == .steady
                 ? "Continuous cardio at one effort."
                 : "Alternating work and recovery periods with audio and haptic cues.")
                .foregroundStyle(CadenceTheme.textSecondary)
        }
        .sheet(isPresented: $showingPicker) {
            IntervalPickerView(
                selectedID: interval.protocolID,
                onSelect: { id in
                    interval.select(id)
                    settings.lastIntervalProtocolID = id
                    showingPicker = false
                },
                onClose: { showingPicker = false }
            )
        }
    }
}

struct CardioModeSelectionContent: View {
    @Binding var mode: CardioTrainingMode
    @Binding var interval: CardioIntervalSelection
    @Binding var showingPicker: Bool

    var body: some View {
        HStack(spacing: CadenceTheme.cardSpacing) {
            ForEach(CardioTrainingMode.allCases) { option in
                Button {
                    mode = option
                } label: {
                    VStack(spacing: 8) {
                        if option == .steady {
                            PhoneCardioSteadyGlyph()
                        } else {
                            PhoneCardioIntervalsGlyph()
                        }
                        Text(option == .steady ? "Steady state" : "Intervals")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(mode == option ? CadenceTheme.accentText : CadenceTheme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: 76)
                    .padding(.vertical, 8)
                    .background(mode == option ? CadenceTheme.accent.opacity(0.12) : CadenceTheme.raisedSurface,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(mode == option ? CadenceTheme.accent : CadenceTheme.separator,
                                          lineWidth: mode == option ? 2 : 1)
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(option == .steady ? "cardio.mode.steady" : "cardio.mode.intervals")
                .accessibilityAddTraits(mode == option ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cardio.mode")

        if mode == .intervals {
            Button {
                showingPicker = true
            } label: {
                HStack(spacing: CadenceTheme.rowGap) {
                    Image(systemName: "timer")
                        .cadenceFont(.title)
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
                    Text("Change…")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.accentText)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cardio.interval.change")
            .accessibilityLabel("Change interval, currently \(interval.title), \(interval.subtitle)")
        }
    }
}

/// Compact version for screens laid out with a plain VStack rather than a Form
/// (the pre-workout HR gate and the Watch setup). It owns the picker sheet so
/// every entry point persists the same last-used interval.
struct CardioModeCompactPicker: View {
    @Binding var mode: CardioTrainingMode
    @Binding var interval: CardioIntervalSelection
    @Environment(AppSettings.self) private var settings
    @State private var showingPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
            CardioModeSelectionContent(mode: $mode, interval: $interval,
                                       showingPicker: $showingPicker)
        }
        .padding(CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CadenceTheme.raisedSurface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .sheet(isPresented: $showingPicker) {
            IntervalPickerView(
                selectedID: interval.protocolID,
                onSelect: { id in
                    interval.select(id)
                    settings.lastIntervalProtocolID = id
                    showingPicker = false
                },
                onClose: { showingPicker = false }
            )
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


/// Phone counterpart of the Watch's continuous Steady state glyph.
struct PhoneCardioSteadyGlyph: View {
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { _ in
                Capsule()
                    .fill(CadenceTheme.accent)
                    .frame(width: 16, height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Phone counterpart of the Watch's alternating work/rest bars.
struct PhoneCardioIntervalsGlyph: View {
    private let heights: [CGFloat] = [18, 7, 26, 12, 10]

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, height in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(CadenceTheme.accentText)
                    .frame(width: 10, height: height)
            }
        }
        .accessibilityHidden(true)
    }
}
