import AVFoundation
import Foundation

/// Speaks the current pose name during a yoga routine. Uses the app's cue audio
/// session so it mixes with background music instead of pausing it.
@MainActor
final class YogaVoiceCoach {
    private let synth: AVSpeechSynthesizer = {
        let synth = AVSpeechSynthesizer()
        synth.usesApplicationAudioSession = true
        return synth
    }()
    private var sessionActive = false

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        activateSession()
        synth.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synth.speak(utterance)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        guard sessionActive else { return }
        WorkoutAudioSession.deactivateSession()
        sessionActive = false
    }

    private func activateSession() {
        guard !sessionActive else { return }
        WorkoutAudioSession.configureForCues()
        sessionActive = true
    }
}
