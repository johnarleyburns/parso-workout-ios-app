import SwiftUI
import CadenceCore

/// Cladiron Watch v4 screen 072 — practice complete: routine duration, counted
/// poses, and Done returning to the library.
struct WatchYogaSummaryView: View {
    let plan: YogaRoutinePlan
    let practiceSeconds: Int
    let completedSteps: Int
    let onDone: () -> Void
    var showsTitle: Bool = true

    var body: some View {
        Group {
            if showsTitle {
                titledContent
            } else {
                content
            }
        }
    }

    private var titledContent: some View {
        content
            .watchScreenTitle("Summary", showsBack: false)
    }

    private var content: some View {
        WatchSummaryScrollView {
            VStack(spacing: 8) {
                WatchTitleSubtitleCard(
                    title: plan.title,
                    subtitle: timeText(practiceSeconds))
                    .accessibilityIdentifier("watchYoga.summary.routine")
                WatchTitleSubtitleCard(
                    title: String(localized: "Poses"),
                    subtitle: String(localized: "\(min(completedSteps, plan.steps.count)) of \(plan.steps.count)"))
                    .accessibilityIdentifier("watchYoga.summary.poses")
                Button("Done") { onDone() }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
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
