import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Left pager face for active Yoga: four equal icon controls, matching the
/// Strength workout's controls page — Pause/Resume, End practice, Skip pose,
/// and List poses.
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
                    YogaSummaryFaceButton(title: runner.isPaused ? "Resume" : "Pause",
                                          systemImage: runner.isPaused ? "play.fill" : "pause.fill",
                                          tint: WatchTone.intervals)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(runner.isPaused ? "watchYoga.resume" : "watchYoga.pause")

                Button {
                    WatchHaptics.tap()
                    onEnd()
                } label: {
                    YogaSummaryFaceButton(title: "End practice",
                                          systemImage: WatchPhasePresentation.endSystemImage,
                                          tint: WatchTone.heart)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.paused.end")

                Button {
                    WatchHaptics.tap()
                    onSkipPose()
                } label: {
                    YogaSummaryFaceButton(title: "Skip pose", systemImage: "forward.end.fill",
                                          tint: WatchTone.cardio)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchYoga.skipPose")

                Button {
                    WatchHaptics.tap()
                    onListPoses()
                } label: {
                    YogaSummaryFaceButton(title: "List poses", systemImage: "list.bullet",
                                          tint: WatchTone.accent)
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

/// One of the four equal Yoga controls; the same tile as `controlTile` on the
/// Strength controls page.
private struct YogaSummaryFaceButton: View {
    let title: LocalizedStringKey
    let systemImage: String
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .watchTitle()
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(title)
                .watchBodyBold()
                .foregroundStyle(WatchTone.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 62)
        .padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .contentShape(Rectangle())
    }
}
