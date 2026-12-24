import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension HomeView {
    @ViewBuilder
    var dashboardTransientOverlays: some View {
        // HR gate — appears before the get-ready countdown so the user can
        // connect HR, see live data, then press Start Workout.
        if let kind = hrGateKind {
            let modeControls = hrGateModeControls(for: kind)
            PreWorkoutHRView(
                workoutType: kind.cardioType,
                showsIntensityEstimate: true,
                cardioMode: modeControls?.mode,
                intervalSelection: modeControls?.interval,
                onContinue: { source, estimate in
                    hrGateKind = nil
                    captureHR = source != .none
                    pendingCardioEstimate = source == .none ? estimate : nil
                    proceedFromHRGate(kind, useHR: source != .none)
                },
                onCancel: {
                    hrGateKind = nil
                    resetAbandonedQuickCardio()
                })
                .transition(.identity)
                .zIndex(2)
        }
        if let p = pending {
            PreWorkoutCountdownView(
                seconds: settings.preWorkoutCountdown,
                soundsEnabled: settings.workoutSounds,
                onStart: {
                    let k = p.kind
                    var t = Transaction(); t.disablesAnimations = true
                    withTransaction(t) { launch(k, startCue: .single); pending = nil }
                },
                onCancel: { pending = nil })
                .transition(.identity)
                .zIndex(1)
        }
    }

    /// Indoor timer cardio gets the mode choice on the HR gate because it has no
    /// dedicated goal/setup sheet. Goal-sheet and interval starts already chose
    /// their mode, so they must not show it twice.
    func hrGateModeControls(for kind: PendingWorkout.Kind)
        -> (mode: Binding<CardioTrainingMode>, interval: Binding<CardioIntervalSelection>)? {
        guard case .timer = kind else { return nil }
        return ($pendingCardioMode, $pendingCardioInterval)
    }

}
