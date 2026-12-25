import AVFoundation
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Speaks each finished mile or kilometer over whatever the person listens to.
@MainActor
final class SplitAnnouncer: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SplitAnnouncer()

    private let synthesizer: AVSpeechSynthesizer = {
        let s = AVSpeechSynthesizer()
        s.usesApplicationAudioSession = true
        return s
    }()

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    func announce(_ cue: SplitCue) {
        Haptics.play(.setLogged)
        WorkoutAudioSession.beginSpeech()
        synthesizer.speak(AVSpeechUtterance(string: SplitCuePhrase.spoken(cue)))
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in WorkoutAudioSession.endSpeechCue(keepActive: false) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in WorkoutAudioSession.endSpeechCue(keepActive: false) }
    }
}

extension AppModel {
    /// Called from ticks and location updates; each split is reported once.
    func announceSplitIfDue() {
        guard let session = phoneCardio.session, let context = phoneCardioContexts[session.id],
              let recorder = context.recorder, recorder.isRecording, !recorder.isPaused,
              let cue = context.splitCues?.update(distanceMeters: recorder.distanceMeters,
                                                  movingSeconds: recorder.movingSeconds()) else { return }
        guard ActivityPreferences.shared.splitCues else { return }
        SplitAnnouncer.shared.announce(cue)
    }
}

/// On or off, worded in the person's own unit.
struct SplitCueToggle: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var preferences = ActivityPreferences.shared
        Toggle(isOn: $preferences.splitCues) {
            settings.distanceUnit == .miles ? Text("Announce every mile") : Text("Announce every kilometer")
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .accessibilityIdentifier("cardio.splitCues")
    }
}
