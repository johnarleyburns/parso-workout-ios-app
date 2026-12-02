import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Plays haptic cues on watchOS driven by the pure `IntervalCueDecider` logic.
/// Boxing uses a stronger pattern; HIIT uses soft taps.
@Observable
@MainActor
final class WatchIntervalHaptics {
    private let device = WKInterfaceDevice.current()
    private let audio = WatchIntervalCuePlayer()
    private var owner: UUID { audio.owner }
    private let voice = WatchWorkoutVoiceCoach.shared
    private var decider = IntervalCueDecider()
    private var didPlayCompletion = false

    func tick(runner: IntervalRunner, soundsEnabled: Bool, spokenEnabled: Bool,
              isBoxing: Bool, currentRound: Int) {
        guard !runner.isComplete else {
            if !didPlayCompletion {
                // The completion cue is owned by `WatchIntervalView`'s summary
                // transition (three bells or three haptics) so manual End and
                // natural completion share one path.
                didPlayCompletion = true
                decider = IntervalCueDecider()
            }
            return
        }
        didPlayCompletion = false

        let cues = decider.cues(
            phaseKind: runner.phaseKind,
            currentPhaseID: runner.currentPhaseID,
            phaseRemaining: runner.phaseRemaining,
            phaseDuration: runner.phaseDuration,
            nextPhaseKind: runner.nextPhaseKind,
            isPaused: runner.isPaused,
            isComplete: runner.isComplete
        )

        for cue in cues {
            switch cue {
            case .warning:
                if spokenEnabled {
                    voice.speak(.warning(seconds: max(1, Int(runner.phaseRemaining.rounded()))),
                                owner: owner, enabled: true)
                } else {
                    device.play(.directionUp)
                    audio.warning(soundsEnabled: soundsEnabled, isBoxing: isBoxing)
                }
            case .countdownTick:
                if !spokenEnabled { device.play(.click) }
            case .getReady(let second):
                if !spokenEnabled { device.play(.click) }
                if second == 3, spokenEnabled {
                    voice.speak(.warning(seconds: nil), owner: owner, enabled: true)
                }
            case .phaseTransition(let kind):
                let voiceKind: String
                switch kind {
                case .work: voiceKind = "work"
                case .rest: voiceKind = "rest"
                case .warmup: voiceKind = "warmup"
                case .cooldown: voiceKind = "cooldown"
                }
                if spokenEnabled {
                    // Speech replaces every bell and tap for this boundary.
                    voice.speak(.phase(kind: voiceKind,
                                       round: isBoxing && kind == .work ? currentRound : nil),
                                owner: owner, enabled: true)
                } else {
                    switch kind {
                    case .work:
                        if isBoxing { device.play(.notification) }
                        playHapticSequence(.success, count: isBoxing ? 2 : 3)
                    case .rest:
                        if isBoxing { device.play(.notification) }
                        playHapticSequence(.directionDown, count: isBoxing ? 2 : 3)
                    case .warmup:
                        playHapticSequence(.directionUp, count: 2)
                    case .cooldown:
                        // The final work period ends into the cool-down; give HIIT
                        // the same three-cue boundary as every other work end.
                        playHapticSequence(.directionDown, count: isBoxing ? 2 : 3)
                    }
                    if !isBoxing, kind == .work || kind == .rest || kind == .cooldown {
                        audio.triple(soundsEnabled: soundsEnabled)
                    } else {
                        audio.phaseTransition(soundsEnabled: soundsEnabled, isBoxing: isBoxing)
                    }
                }
                decider.reset()
            }
        }
    }

    func stop() {
        decider = IntervalCueDecider()
        didPlayCompletion = false
        audio.stop()
        voice.stop(owner: owner)
    }

    private func playHapticSequence(_ type: WKHapticType, count: Int) {
        for index in 0..<count {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.14) { [device] in
                device.play(type)
            }
        }
    }
}
