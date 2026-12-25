import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Watch interval chooser. The same catalog and fallback as the phone; picking
/// a row closes immediately and updates the setup screen.
struct WatchIntervalPickerView: View {
    let selectedID: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var detailOption: IntervalProtocolOption?

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(IntervalProtocolCatalog.all) { option in
                    let selected = option.id == selectedID
                    Button {
                        WatchHaptics.tap()
                        detailOption = option
                    } label: {
                        WatchTitleSubtitleCard(
                            title: option.title,
                            subtitle: option.subtitle,
                            fill: selected ? WatchTone.accentSoft : WatchTone.surface,
                            showsChevron: true,
                            showsCheck: selected,
                            titleColor: selected ? WatchTone.accent : WatchTone.primary)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.interval.preset.\(option.id)")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchIntervals.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Intervals", showsBack: false)
        .sheet(item: $detailOption) { option in
            NavigationStack {
                WatchIntervalInfoView(
                    option: option,
                    actionTitle: option.id == selectedID
                        ? String(localized: "Change") : String(localized: "Select"),
                    onAction: {
                        detailOption = nil
                        onSelect(option.id)
                        dismiss()
                    })
            }
        }
    }
}

/// Cladiron Watch v4 screen 056 — understand timing before starting.
struct WatchIntervalInfoView: View {
    let option: IntervalProtocolOption
    var actionTitle: String? = nil
    var onAction: (() -> Void)? = nil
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
                    title: String(localized: "\(rounds) rounds"),
                    showsChevron: true)
                    .accessibilityIdentifier("watch.interval.info.rounds")
                WatchTitleSubtitleCard(
                    title: String(localized: "Work"),
                    subtitle: String(localized: "\(workSeconds) seconds"))
                    .accessibilityIdentifier("watch.interval.info.work")
                if restSeconds > 0 {
                    WatchTitleSubtitleCard(
                        title: String(localized: "Rest"),
                        subtitle: String(localized: "\(restSeconds) seconds"))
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
                if let actionTitle, let onAction {
                    Button {
                        WatchHaptics.tap()
                        onAction()
                    } label: {
                        Text(actionTitle)
                            .watchBodyBold()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watch.interval.info.select")
                    Button("Back") {
                        WatchHaptics.tap()
                        dismiss()
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .accessibilityIdentifier("watch.interval.info.back")
                } else {
                    Button("Done") { dismiss() }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                        .accessibilityIdentifier("watch.interval.info.done")
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(verbatim: option.title, showsBack: false)
        .accessibilityIdentifier("watch.interval.info")
    }
}
