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
        Picker("Workout style", selection: $mode) {
            ForEach(CardioTrainingMode.allCases) { mode in
                Label(mode.title, systemImage: mode.symbol).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("cardio.mode")

        if mode == .intervals {
            Button {
                showingPicker = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "timer")
                        .font(CadenceType.title)
                        .foregroundStyle(.tint)
                        .frame(minWidth: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(interval.title)
                            .font(CadenceType.bodySemibold)
                            .foregroundStyle(.primary)
                        Text(interval.subtitle)
                            .font(CadenceType.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Text("Change…")
                        .font(CadenceType.bodySemibold)
                        .foregroundStyle(.tint)
                }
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
        VStack(alignment: .leading, spacing: 10) {
            CardioModeSelectionContent(mode: $mode, interval: $interval,
                                       showingPicker: $showingPicker)
        }
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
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
                Button {
                    onSelect(option.id)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(option.title).font(CadenceType.bodySemibold)
                            Text(option.subtitle)
                                .font(CadenceType.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Button {
                            infoOption = option
                        } label: {
                            Image(systemName: "info.circle")
                                .font(CadenceType.body)
                                .foregroundStyle(Color.accentColor)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("About \(option.title)")
                        Image(systemName: option.id == selectedID ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(option.id == selectedID ? Color.accentColor : Color.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("interval.preset.\(option.id)")
            }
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
