import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Optional warm-up countdown shown before the first set of a strength workout.
/// The single green checkmark (or the timer reaching zero) skips warm-up and
/// moves on to the first set.
struct WatchWarmUpView: View {
    let model: WatchStrengthFlowModel
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var ticker: Task<Void, Never>?

    var body: some View {
        WatchPhaseTimerView(
            title: WatchPhasePresentation.warmUpTitle,
            tint: WatchTone.warmUp,
            remaining: model.warmupTimerModel.remaining,
            bpm: watchManager.currentBPM,
            centerAccessibilityLabel: Text("Skip"),
            identifierPrefix: "watchWarmup",
            centerAccessibilityIdentifier: "watchWarmup.skip",
            onCenter: {
                WatchHaptics.success()
                model.endWarmup()
            },
            progress: model.warmupTimerModel.progress)
        .onAppear {
            ticker?.cancel()
            ticker = Task { @MainActor in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    if Task.isCancelled { break }
                    model.warmupTimerModel.tick()
                    if model.warmupTimerModel.remaining <= 0 {
                        WatchHaptics.success()
                        model.endWarmup()
                        break
                    }
                }
            }
        }
        .onDisappear { ticker?.cancel() }
    }
}
