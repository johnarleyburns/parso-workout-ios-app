import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Details from interval controls: every phase in order, with what is done,
/// what is running now and what remains. Opens at the current phase.
struct WatchIntervalDetailsView: View {
    let plan: IntervalPlan
    let runner: IntervalRunner
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let checklist = IntervalPhaseChecklist(plan: plan, currentIndex: runner.currentPhaseIndex)
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 4) {
                    HStack {
                        Text("Done")
                        Spacer(minLength: 4)
                        Text(verbatim: "\(checklist.doneCount)/\(checklist.rows.count)").monospacedDigit()
                    }
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("watchInterval.details.progress")
                    ForEach(checklist.rows) { row in
                        WatchIntervalDetailsRow(row: row, runner: runner).id(row.id)
                    }
                    Button("Back") {
                        WatchHaptics.tap()
                        dismiss()
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary))
                    .padding(.top, 4)
                    .accessibilityIdentifier("watchInterval.details.back")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            }
            .onAppear {
                if let id = checklist.currentRowID { scroll.scrollTo(id, anchor: .center) }
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Details", showsBack: false)
        .accessibilityIdentifier("watchInterval.details.list")
    }
}

/// Only the current row reads the running clock.
private struct WatchIntervalDetailsRow: View {
    let row: IntervalPhaseChecklist.Row
    let runner: IntervalRunner

    private var isCurrent: Bool { row.status == .current }

    private var symbol: String {
        switch row.status {
        case .done: "checkmark.circle.fill"
        case .current: "play.circle.fill"
        case .upcoming: "circle"
        }
    }

    private var tint: Color {
        switch row.kind {
        case .warmup: WatchTone.warmUp
        case .work: WatchTone.heart
        case .rest: WatchTone.cardio
        case .cooldown: WatchTone.coolDown
        }
    }

    private var statusText: Text {
        switch row.status {
        case .done: Text("Done")
        case .current: Text("Current")
        case .upcoming: Text("Remaining")
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .watchBodySemibold()
                .foregroundStyle(row.status == .done ? WatchTone.secondary : tint)
                .accessibilityLabel(statusText)
            Text(verbatim: row.title)
                .watchBodySemibold()
                .foregroundStyle(row.status == .done ? WatchTone.secondary : WatchTone.primary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(verbatim: WatchIntervalTint.formatTime(isCurrent ? runner.phaseRemaining : row.duration))
                .watchBodySemibold()
                .monospacedDigit()
                .foregroundStyle(isCurrent ? tint : WatchTone.secondary)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .background(isCurrent ? WatchTone.surface : Color.clear,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
        .accessibilityIdentifier("watchInterval.details.phase.\(row.id)")
    }
}
