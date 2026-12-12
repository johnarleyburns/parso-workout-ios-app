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
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(WatchType.title)
                    .foregroundStyle(.green)
                Text("Session complete")
                    .font(WatchType.title)
                Text(plan.title)
                    .font(WatchType.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                WatchSummaryMetricRow(label: String(localized: "Practice"),
                                      value: timeText(practiceSeconds))
                WatchSummaryMetricRow(label: String(localized: "Poses"),
                                      value: "\(completedSteps)/\(plan.steps.count)")
                Button("Done") { onDone() }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .accessibilityIdentifier("watch.yoga.summary.done")
            }
            .padding(.vertical, 6)
        }
    }

    private func timeText(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
