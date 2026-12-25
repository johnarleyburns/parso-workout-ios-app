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

    func announce(_ text: String) {
        Haptics.play(.setLogged)
        WorkoutAudioSession.beginSpeech()
        synthesizer.speak(AVSpeechUtterance(string: text))
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in WorkoutAudioSession.endSpeechCue(keepActive: false) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in WorkoutAudioSession.endSpeechCue(keepActive: false) }
    }
}

extension AppModel {
    /// Called from ticks and location updates; each split and each step toward
    /// the goal is reported once, together when they fall at the same moment.
    func announceSplitIfDue() {
        guard let session = phoneCardio.session, let context = phoneCardioContexts[session.id],
              let recorder = context.recorder, recorder.isRecording, !recorder.isPaused else { return }
        let distance = recorder.distanceMeters, moving = recorder.movingSeconds()
        var phrases: [String] = []
        if let cue = context.splitCues?.update(distanceMeters: distance, movingSeconds: moving),
           ActivityPreferences.shared.splitCues {
            phrases.append(SplitCuePhrase.spoken(cue))
        }
        if let cue = context.goalCues?.update(distanceMeters: distance), phoneCardioSettings?.workoutSounds != false {
            phrases.append(SplitCuePhrase.spoken(cue, movingSeconds: moving))
        }
        guard !phrases.isEmpty else { return }
        SplitAnnouncer.shared.announce(phrases.joined(separator: " "))
    }

    /// Miles go missing when a paused workout is forgotten, so say so once.
    func remindThatWorkoutIsPaused() {
        guard phoneCardio.session != nil else { return }
        if phoneCardioSettings?.workoutSounds == false {
            Haptics.play(.setLogged)
        } else {
            SplitAnnouncer.shared.announce(String(localized: "You're moving, but your workout is paused."))
        }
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
