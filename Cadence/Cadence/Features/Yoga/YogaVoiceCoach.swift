import AVFoundation
import Foundation

/// Speaks the current pose name during a yoga routine. Uses the app's cue audio
/// session so it mixes with background music instead of pausing it, and holds a
/// session lease only for the utterance; when speech ends (or is cancelled) the
/// lease releases and any speech ducking is cleared so music returns to full
/// level between poses.
@MainActor
final class YogaVoiceCoach: NSObject, AVSpeechSynthesizerDelegate {
    private let synth: AVSpeechSynthesizer = {
        let synth = AVSpeechSynthesizer()
        synth.usesApplicationAudioSession = true
        return synth
    }()
    private var hold: UUID?

    override init() {
        super.init()
        synth.delegate = self
    }

    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        if hold == nil {
            hold = WorkoutAudioSession.acquireHold()
            WorkoutAudioSession.beginSpeech()
        }
        synth.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synth.speak(utterance)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        releaseHold()
    }

    private func releaseHold() {
        guard let token = hold else { return }
        hold = nil
        WorkoutAudioSession.releaseHold(token)
        WorkoutAudioSession.endSpeechCue(keepActive: false)
    }

    private func speechFinished() {
        guard !synth.isSpeaking else { return }
        releaseHold()
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.speechFinished() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.speechFinished() }
    }
}
