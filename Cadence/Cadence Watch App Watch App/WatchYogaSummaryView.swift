import SwiftUI
import CadenceCore

/// Watch receipt after a yoga routine. The local SwiftData row is already saved
/// so the summary is also available from history.
struct WatchYogaSummaryView: View {
    let plan: YogaRoutinePlan
    let practiceSeconds: Int
    let completedSteps: Int
    let onDone: () -> Void

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Label("Session complete", systemImage: "checkmark.circle.fill")
                    .font(WatchType.title)
                    .foregroundStyle(WatchTone.accent)
                Text(plan.title)
                    .font(WatchType.bodySemibold)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                WatchSummaryMetricRow(label: String(localized: "Practice"),
                                      value: timeText(practiceSeconds))
                WatchSummaryMetricRow(label: String(localized: "Poses"),
                                      value: "\(completedSteps)/\(plan.steps.count)")
                Button("Done") { onDone() }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watch.yoga.summary.done")
            }
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
