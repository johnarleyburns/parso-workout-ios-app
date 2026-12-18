import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Watch interval chooser. The same catalog and fallback as the phone; picking
/// a row closes immediately and updates the setup screen.
struct WatchIntervalPickerView: View {
    let selectedID: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var infoOption: IntervalProtocolOption?

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(IntervalProtocolCatalog.all) { option in
                    let selected = option.id == selectedID
                    HStack(spacing: 4) {
                        Button {
                            onSelect(option.id)
                            dismiss()
                        } label: {
                            WatchTitleSubtitleCard(
                                title: option.title,
                                subtitle: option.subtitle,
                                fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                                showsChevron: !selected,
                                showsCheck: selected,
                                titleColor: selected ? WatchTone.accent : WatchTone.primary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("watch.interval.preset.\(option.id)")
                        Button {
                            infoOption = option
                        } label: {
                            Image(systemName: "info.circle")
                                .watchBodySemibold()
                                .foregroundStyle(WatchTone.secondary)
                                .frame(width: 32, height: 48)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("About \(option.title)"))
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Intervals") {
            Button("Cancel") { dismiss() }
                .buttonStyle(.plain)
                .watchCaptionSemibold()
                .foregroundStyle(WatchTone.accent)
        }
        .sheet(item: $infoOption) { option in
            NavigationStack { WatchIntervalInfoView(option: option) }
        }
    }
}

/// Cladiron Watch v4 screen 056 — understand timing before starting.
struct WatchIntervalInfoView: View {
    let option: IntervalProtocolOption
    @Environment(\.dismiss) private var dismiss

    private var rounds: Int { max(1, option.plan.workRounds) }

    private var workSeconds: Int {
        Int(option.plan.phases.first(where: { $0.kind == .work })?.duration.rounded() ?? 0)
    }

    private var restSeconds: Int {
        Int(option.plan.phases.first(where: { $0.kind == .rest })?.duration.rounded() ?? 0)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                WatchTitleSubtitleCard(
                    title: "\(rounds) rounds",
                    showsChevron: true)
                    .accessibilityIdentifier("watch.interval.info.rounds")
                WatchTitleSubtitleCard(
                    title: "Work",
                    subtitle: "\(workSeconds) seconds")
                    .accessibilityIdentifier("watch.interval.info.work")
                if restSeconds > 0 {
                    WatchTitleSubtitleCard(
                        title: "Rest",
                        subtitle: "\(restSeconds) seconds")
                        .accessibilityIdentifier("watch.interval.info.rest")
                }
                Text(option.detail)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !option.citationIDs.isEmpty {
                    WatchCoachLineView(line: WatchCoachLine(text: "Workout sources",
                                                            citationIDs: option.citationIDs))
                }
                Button("Done") { dismiss() }
                    .buttonStyle(WatchPillStyle(kind: .primary))
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(option.title)
        .accessibilityIdentifier("watch.interval.info")
    }
}
