import Foundation
import AVFoundation

/// The single source of truth for how Cladiron's workout cues touch the system
/// audio session. Every beep, bell, and spoken cue routes through here so the
/// app can never pause or duck the user's background audio (music, podcast,
/// nav voice). Centralizing it means future cue code cannot reintroduce ducking.
///
/// We use `.playback` + `.mixWithOthers`: cues are eligible for background audio
/// (required for interval bells/beeps when the device is locked) and mix with
/// other audio without interrupting it. `.duckOthers` is intentionally never
/// requested — the user's priority is non-interference, not making the cue the
/// loudest sound.
///
/// Session ownership is explicit:
/// - long-lived `hold`s (an active interval workout) keep the session up for
///   background timers until the workout ends;
/// - short-lived `cues` cover one tone/bell and release themselves after the
///   sound finishes;
/// - speech explicitly ends any ducking a synthesizer may have requested on
///   the shared session (a deactivate/reactivate cycle) while preserving a
///   still-held background interval session.
/// When the last claim ends the session is deactivated, so music/podcasts
/// return to their normal level instead of staying soft for the app's lifetime.
@MainActor
enum WorkoutAudioSession {
    private static var holds: Set<UUID> = []
    private static var cues: Set<UUID> = []
    private static var activeSpeech = 0
    private static var speechDuckResetPending = false
    private static var speechWatchdog: Task<Void, Never>?
    private static var idleTask: Task<Void, Never>?

    private static var hasActiveClaims: Bool {
        !holds.isEmpty || !cues.isEmpty || activeSpeech > 0
    }

    private static func activateMix() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true, options: [])
    }

    /// Long-lived ownership for an interval workout that needs the session
    /// active for background cue scheduling. Release with `releaseHold`.
    static func acquireHold() -> UUID {
        let token = UUID()
        holds.insert(token)
        activateMix()
        return token
    }

    static func releaseHold(_ token: UUID) {
        guard holds.remove(token) != nil else { return }
        retireIfIdle()
    }

    /// Plays a short cue while holding the session for its audible duration,
    /// then releases it automatically so the session is not kept active all
    /// workout. `play` runs after the session is configured and active.
    static func playCue(duration: TimeInterval, _ play: () -> Void) {
        let token = UUID()
        cues.insert(token)
        activateMix()
        play()
        let seconds = max(0.25, duration) + 0.08
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            guard cues.remove(token) != nil else { return }
            settleAfterCue()
        }
    }

    /// Marks the start of a spoken cue so a short tone releasing mid-speech
    /// cannot toggle the session underneath the synthesizer.
    static func beginSpeech() {
        activeSpeech += 1
        activateMix()
        // Safety net if a synthesizer never reports finish/cancel: never leave
        // the ducking cleanup pending for the rest of a workout.
        speechWatchdog?.cancel()
        speechWatchdog = Task { @MainActor in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled, activeSpeech > 0 else { return }
            activeSpeech = 0
            speechDuckResetPending = false
            resetDucking(keepActive: !holds.isEmpty)
        }
    }

    /// Ends speech safely: deactivates the shared session once so any ducking
    /// introduced by `AVSpeechSynthesizer` ends even if a background interval
    /// hold keeps the session active, then restores mix-only playback.
    static func endSpeechCue(keepActive: Bool) {
        activeSpeech = max(0, activeSpeech - 1)
        guard activeSpeech == 0 else { return }
        speechWatchdog?.cancel()
        speechWatchdog = nil
        if cues.isEmpty {
            resetDucking(keepActive: keepActive)
        } else {
            // A bell/tone is still audible; reset as soon as it finishes.
            speechDuckResetPending = true
        }
    }

    private static func resetDucking(keepActive: Bool) {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        if keepActive || hasActiveClaims {
            try? session.setActive(true, options: [])
        }
    }

    private static func settleAfterCue() {
        if speechDuckResetPending, activeSpeech == 0, cues.isEmpty {
            speechDuckResetPending = false
            resetDucking(keepActive: hasActiveClaims)
        } else {
            retireIfIdle()
        }
    }

    private static func retireIfIdle() {
        guard !hasActiveClaims else { return }
        idleTask?.cancel()
        idleTask = nil
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    static func deactivateSession() {
        holds.removeAll()
        cues.removeAll()
        activeSpeech = 0
        speechDuckResetPending = false
        speechWatchdog?.cancel()
        speechWatchdog = nil
        idleTask?.cancel()
        idleTask = nil
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
