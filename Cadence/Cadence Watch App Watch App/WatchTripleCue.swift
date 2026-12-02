import Foundation
import WatchKit
import CadenceWorkoutFeatures

/// Three unmistakable cues at workout/phase boundaries. Sounds play the same
/// three-bell pattern as boxing; when sounds are off the wrist gets three
/// distinct success taps instead of one easy-to-miss tap.
@MainActor
enum WatchTripleCue {
    static func play(soundsEnabled: Bool) {
        for index in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.14) {
                WKInterfaceDevice.current().play(.success)
            }
        }
        guard soundsEnabled else { return }
        WatchCueAudioHub.shared.bells.triple(.phase, owner: UUID(), enabled: true)
    }
}
