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
                HStack(spacing: 4) {
                    Button {
                        onSelect(option.id)
                        dismiss()
                    } label: {
                        HStack(spacing: 6) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title).font(WatchType.bodySemibold)
                                Text(option.subtitle)
                                    .font(WatchType.caption)
                                    .foregroundStyle(WatchTone.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 2)
                            if option.id == selectedID {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(WatchType.caption)
                                    .foregroundStyle(WatchTone.accent)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watch.interval.preset.\(option.id)")
                    Button {
                        infoOption = option
                    } label: {
                        Image(systemName: "info.circle")
                            .font(WatchType.bodySemibold)
                            .foregroundStyle(WatchTone.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("About \(option.title)")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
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
            VStack(alignment: .leading, spacing: 6) {
                Text(option.title)
                    .font(WatchType.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                Text(option.subtitle)
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Outline")
                    .font(WatchType.captionBold)
                    .foregroundStyle(WatchTone.secondary)
                ForEach(option.plan.phases) { phase in
                    HStack {
                        Text(phase.label).font(WatchType.caption)
                        Spacer(minLength: 4)
                        Text(formatTime(phase.duration))
                            .font(WatchType.caption.monospacedDigit())
                            .foregroundStyle(WatchTone.secondary)
                    }
                }
                Text(option.detail)
                    .font(WatchType.bodySemibold)
                    .fixedSize(horizontal: false, vertical: true)
                if !option.citationIDs.isEmpty {
                    WatchCoachLineView(line: WatchCoachLine(text: "Workout sources",
                                                            citationIDs: option.citationIDs))
                }
                Button("Done") { dismiss() }
                    .buttonStyle(WatchPillStyle(kind: .primary))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityIdentifier("watch.interval.info")
    }

    private func formatTime(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
