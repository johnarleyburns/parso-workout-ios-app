import Foundation
import WatchKit
import CadenceWorkoutFeatures

/// One three-bell boundary cue at workout start/finish. `opening-closing-bell`
/// already contains the three strikes, so it is played exactly once; scheduling
/// a triple sequence of that asset produced nine bells (3 strikes × 3 plays).
/// When spoken cues are on, speech is the single audible cue: the bells and
/// wrist taps are skipped so the workout never talks and rings at the same time.
@MainActor
enum WatchTripleCue {
    static func play(soundsEnabled: Bool, spokenCuesEnabled: Bool) {
        guard !spokenCuesEnabled else { return }
        for index in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.14) {
                WKInterfaceDevice.current().play(.success)
            }
        }
        guard soundsEnabled else { return }
        WatchCueAudioHub.shared.bells.play(.phase, owner: UUID(), enabled: true)
    }
}
