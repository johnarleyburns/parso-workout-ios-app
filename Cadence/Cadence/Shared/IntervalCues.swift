import Foundation
import AVFoundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Non-visual interval cues (field-testing §06/round 4): haptics + bundled bell
/// sounds on every transition, a 30-second warning bell, and optional spoken
/// announcements — so the signal works with the phone in a pocket or for
/// low-vision use. All cue audio mixes with the user's background audio via
/// `WorkoutAudioSession` — it never pauses or ducks it.
///
/// Boxing keeps its own round bell (`opening-closing-bell.mp3` + `warning-bell.mp3`).
/// Non-boxing intervals use soft system beeps for a calmer experience.
@MainActor
final class IntervalCues: NSObject, AVSpeechSynthesizerDelegate {
    var spokenEnabled = false
    /// When true, use the bundled MP3 bells (boxing). When false, use soft system beeps.
    var isBoxing = false
    /// Mirrors `AppSettings.celebrationStyle` (set by the owning view, same
    /// pattern as `spokenEnabled`/`isBoxing`). Gates the sound/speech
    /// accompaniment on the workout-complete cue in `completed()` through
    /// `CuePolicy`/`CelebrationCuePlayer`: `.full` plays it, `.quiet` and
    /// `.off` keep only the haptic (and `.off` suppresses the haptic too).
    var celebrationStyle: CelebrationStyle = .full
    private let synth: AVSpeechSynthesizer = {
        let s = AVSpeechSynthesizer()
        // Route speech through the app's `.mixWithOthers` session so spoken cues
        // never pause or duck the user's background audio.
        s.usesApplicationAudioSession = true
        return s
    }()
    /// Long-lived session hold for the interval workout (keeps background cues
    /// schedulable); released on workout exit.
    private var sessionHold: UUID?

    /// Opening/closing bell (round start & end) and the 30-second warning bell,
    /// from the bundled MP3s. Preloaded so playback is instant. Only used for boxing.
    private let bell = IntervalCues.player(named: "opening-closing-bell")
    private let warningBell = IntervalCues.player(named: "warning-bell")

    override init() {
        super.init()
        synth.delegate = self
    }

    private static func player(named name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else { return nil }
        let p = try? AVAudioPlayer(contentsOf: url)
        p?.prepareToPlay()
        return p
    }

    private func play(_ player: AVAudioPlayer?) {
        activateSession()
        guard let player else { return }
        WorkoutAudioSession.playCue(duration: player.duration) {
            player.currentTime = 0
            player.play()
        }
    }

    private func activateSession() {
        guard sessionHold == nil else { return }
        sessionHold = WorkoutAudioSession.acquireHold()
    }

    /// Marks the cue session inactive. With the `.playback` category we hold the
    /// audio session while cues are running; deactivating hands it back to any
    /// concurrent audio app (music, podcast) that was mixing in.
    func deactivate() {
        synth.stopSpeaking(at: .immediate)
        sessionHold = nil
        WorkoutAudioSession.deactivateSession()
    }

    /// Fire on entering a new phase — boxing: opening/closing bell; non-boxing: soft tick.
    func phaseChanged(to kind: IntervalPhaseKind, label: String) {
        if isBoxing {
            play(bell)
        } else {
            activateSession()
            TonePlayer.playTick()
        }
        switch kind {
        case .work: Haptics.play(.intervalWork)
        case .rest, .cooldown: Haptics.play(.intervalRest)
        case .warmup: Haptics.play(.setLogged)
        }
        if spokenEnabled { speak(spokenPhrase(for: kind, label: label)) }
    }

    /// 30-second warning during a work phase. Boxing: warning bell; non-boxing: soft alert beep.
    func warning() {
        if isBoxing {
            play(warningBell)
        } else {
            activateSession()
            TonePlayer.playAlert()
        }
        Haptics.play(.restEnding)
    }

    /// Final-3-seconds tick (haptic only; the bells/beeps carry the audio).
    func countdownTick() {
        Haptics.play(.restEnding)
    }

    /// One tick of the 3-2-1 "get ready" countdown before a workout/interval
    /// starts. Speaks "Get ready" on the first tick when spoken cues are on.
    func getReady(second: Int) {
        activateSession()
        TonePlayer.playTick()
        Haptics.play(.restEnding)
        if spokenEnabled, second == 3 { speak(String(localized: "Get ready")) }
    }

    func completed() {
        // Gated through CuePolicy (via CelebrationCuePlayer): `.off` suppresses
        // this celebration cue entirely; `.quiet` keeps the haptic but drops
        // the bell/beep + spoken "Workout complete"; `.full` plays both.
        guard let decision = CelebrationCuePlayer(celebrationStyle: celebrationStyle).decide(for: .dayCompleted) else { return }
        if decision.playsSound {
            if isBoxing {
                play(bell)
            } else {
                activateSession()
                TonePlayer.playAlert()
            }
        }
        Haptics.play(decision.kind)
        if decision.playsSound, spokenEnabled { speak(String(localized: "Workout complete")) }
    }

    private func speak(_ text: String) {
        activateSession()
        WorkoutAudioSession.beginSpeech()
        let u = AVSpeechUtterance(string: text)
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        synth.speak(u)
    }

    private func speechEnded() {
        guard sessionHold != nil else { return }
        WorkoutAudioSession.endSpeechCue(keepActive: true)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.speechEnded() }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.speechEnded() }
    }

    private func spokenPhrase(for kind: IntervalPhaseKind, label: String) -> String {
        switch kind {
        case .work: return label.replacingOccurrences(of: "·", with: ",")
        case .rest: return String(localized: "Rest")
        case .warmup: return String(localized: "Warm up")
        case .cooldown: return String(localized: "Cool down")
        }
    }
}
