import SwiftUI
import CadenceCore

/// Left pager face for active Yoga: four equal controls only —
/// Pause/Resume, End practice, Skip pose, and List poses.
struct WatchYogaPauseSummaryView: View {
    let runner: YogaRoutineRunner
    let locale: Locale
    let onPause: () -> Void
    let onResume: () -> Void
    let onSkipPose: () -> Void
    let onListPoses: () -> Void
    let onEnd: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 6) {
                Button {
                    WatchHaptics.tap()
                    if runner.isPaused { onResume() } else { onPause() }
                } label: {
                    YogaSummaryFaceButton(title: runner.isPaused ? "Resume" : "Pause")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(runner.isPaused ? "watchYoga.resume" : "watchYoga.pause")

                Button {
                    WatchHaptics.tap()
                    onEnd()
                } label: {
                    YogaSummaryFaceButton(title: "End practice", destructive: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.paused.end")

                Button {
                    WatchHaptics.tap()
                    onSkipPose()
                } label: {
                    YogaSummaryFaceButton(title: "Skip pose")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.skipPose")

                Button {
                    WatchHaptics.tap()
                    onListPoses()
                } label: {
                    YogaSummaryFaceButton(title: "List poses")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.listPoses")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityIdentifier("watchYoga.summaryFace")
    }
}

/// One of the four equal Yoga summary-face controls.
private struct YogaSummaryFaceButton: View {
    let title: LocalizedStringKey
    var destructive: Bool = false

    var body: some View {
        Text(title)
            .watchBodyBold()
            .foregroundStyle(destructive ? Color.red : WatchTone.primary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .frame(maxWidth: .infinity, minHeight: 64)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(WatchTone.surface))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(WatchTone.surfaceRaised, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
