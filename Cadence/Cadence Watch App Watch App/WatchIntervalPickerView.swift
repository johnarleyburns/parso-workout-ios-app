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
        List {
            ForEach(IntervalProtocolCatalog.all) { option in
                Button {
                    onSelect(option.id)
                    dismiss()
                } label: {
                    HStack(spacing: 6) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.title).font(WatchType.captionSemibold)
                            Text(option.subtitle)
                                .font(WatchType.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 2)
                        Button {
                            infoOption = option
                        } label: {
                            Image(systemName: "info.circle")
                                .font(WatchType.caption)
                                .foregroundStyle(.tint)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("About \(option.title)")
                        if option.id == selectedID {
                            Image(systemName: "checkmark.circle.fill")
                                .font(WatchType.caption)
                                .foregroundStyle(.green)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.interval.preset.\(option.id)")
            }
        }
        .navigationTitle("Interval")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
        .sheet(item: $infoOption) { option in
            WatchIntervalInfoView(option: option)
        }
    }
}

struct WatchIntervalInfoView: View {
    let option: IntervalProtocolOption
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(option.title).font(WatchType.bodyBold)
                Text(option.subtitle).font(WatchType.caption).foregroundStyle(.secondary)
                Text(option.detail).font(WatchType.caption)
                Text("Outline").font(WatchType.captionBold).padding(.top, 4)
                ForEach(option.plan.phases) { phase in
                    HStack {
                        Text(phase.label).font(WatchType.caption)
                        Spacer(minLength: 4)
                        Text(formatTime(phase.duration))
                            .font(WatchType.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .padding(.top, 6)
            }
            .padding(.horizontal, 4)
        }
        .accessibilityIdentifier("watch.interval.info")
    }

    private func formatTime(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
