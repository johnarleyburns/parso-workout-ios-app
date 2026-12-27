import AVFoundation
import CadenceFeatures
import CadenceWorkoutFeatures
import WatchKit

/// Spoken cues, played as ordinary mixed audio.
///
/// `AVSpeechSynthesizer.speak` lowers every other app's audio through its own
/// speech path and can leave it lowered after the utterance, whatever the app's
/// session options say. During a workout that made music on the Watch almost
/// inaudible. So the synthesizer only ever renders to a file here (`write`),
/// and the clip plays through `AVAudioPlayer` under the coordinator's
/// `.mixWithOthers` session, exactly like the bells. Never call `speak`.
@MainActor
final class WatchAVSpeechDriver: NSObject, WatchCueSpeechDriving {
    var onEvent: (@MainActor @Sendable (WatchSpeechEvent) -> Void)?

    /// Everything one cue owns. Each cue has its own synthesizer, so cancelling
    /// one can never drop the next.
    private struct Job {
        var synthesizer: AVSpeechSynthesizer?
        var writer: WatchSpeechClipWriter?
        var player: AVAudioPlayer?
        var proxy: WatchClipPlayerProxy?
    }

    private var jobs: [UUID: Job] = [:]
    /// Clips rendered ahead, by their text, kept for the whole run of the app.
    private var ready: [String: URL] = [:]
    private var preparing: [String: Job] = [:]

    func prepare(text: String) {
        guard ready[text] == nil, preparing[text] == nil else { return }
        preparing[text] = render(text, name: UUID()) { [weak self] succeeded in
            guard let self, let job = self.preparing.removeValue(forKey: text) else { return }
            job.synthesizer?.delegate = nil
            if succeeded { self.ready[text] = job.writer?.url } else { job.writer?.discard() }
        }
    }

    func enqueue(id: UUID, text: String) {
        if let url = ready[text], FileManager.default.fileExists(atPath: url.path) {
            jobs[id] = Job()
            play(id, url: url)
            return
        }
        jobs[id] = render(text, name: id) { [weak self] succeeded in self?.rendered(id, succeeded: succeeded) }
    }

    private func render(_ text: String, name: UUID, done: @escaping @MainActor @Sendable (Bool) -> Void) -> Job {
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.48
        utterance.volume = 1
        if let voice = AVSpeechSynthesisVoice(language: Locale.current.identifier)
            ?? AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier ?? "en-US") {
            utterance.voice = voice
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("watch-cue-\(name.uuidString)")
            .appendingPathExtension("caf")
        let writer = WatchSpeechClipWriter(url: url) { succeeded in
            Task { @MainActor in done(succeeded) }
        }
        let synthesizer = AVSpeechSynthesizer()
        synthesizer.usesApplicationAudioSession = true
        synthesizer.delegate = writer
        synthesizer.write(utterance, toBufferCallback: Self.bufferHandler(writer))
        return Job(synthesizer: synthesizer, writer: writer)
    }

    func cancel(id: UUID) {
        guard let job = jobs.removeValue(forKey: id) else { return }
        tearDown(job)
    }

    func reset() {
        let all = jobs.values
        jobs.removeAll()
        for job in all { tearDown(job) }
    }

    /// AVFoundation calls this off the main actor, so it is formed outside it.
    nonisolated private static func bufferHandler(_ writer: WatchSpeechClipWriter)
        -> @Sendable (AVAudioBuffer) -> Void {
        { buffer in writer.append(buffer) }
    }

    private func rendered(_ id: UUID, succeeded: Bool) {
        guard let job = jobs[id] else { return }
        guard succeeded, let url = job.writer?.url else {
            fail(id)
            return
        }
        play(id, url: url)
    }

    private func play(_ id: UUID, url: URL) {
        guard var job = jobs[id], let player = try? AVAudioPlayer(contentsOf: url) else {
            fail(id)
            return
        }
        let proxy = WatchClipPlayerProxy { [weak self] finished in
            Task { @MainActor [weak self] in self?.played(id, finished: finished) }
        }
        player.delegate = proxy
        job.player = player
        job.proxy = proxy
        jobs[id] = job
        player.prepareToPlay()
        guard player.play() else {
            fail(id)
            return
        }
        onEvent?(.started(id))
    }

    private func played(_ id: UUID, finished: Bool) {
        // A cancelled cue already removed its job, so a late callback is ignored.
        guard let job = jobs.removeValue(forKey: id) else { return }
        tearDown(job)
        onEvent?(finished ? .finished(id) : .failed(id))
    }

    /// A cue that cannot be rendered is felt instead of spoken; falling back to
    /// `speak` would quiet the music again.
    private func fail(_ id: UUID) {
        guard let job = jobs.removeValue(forKey: id) else { return }
        tearDown(job)
        WKInterfaceDevice.current().play(.notification)
        onEvent?(.failed(id))
    }

    private func tearDown(_ job: Job) {
        job.synthesizer?.delegate = nil
        job.synthesizer?.stopSpeaking(at: .immediate)
        job.player?.delegate = nil
        job.player?.stop()
        job.writer?.discard()
    }
}

/// Collects one cue's rendered audio into a file. AVFoundation delivers buffers
/// and delegate callbacks on its own queues; all state is guarded by `lock`.
final class WatchSpeechClipWriter: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    let url: URL
    private let lock = NSLock()
    private var file: AVAudioFile?
    private var hasAudio = false
    private var isDone = false
    private let completion: @Sendable (Bool) -> Void

    init(url: URL, completion: @escaping @Sendable (Bool) -> Void) {
        self.url = url
        self.completion = completion
    }

    func append(_ buffer: AVAudioBuffer) {
        guard let pcm = buffer as? AVAudioPCMBuffer else {
            finish(succeeded: false)
            return
        }
        // An empty buffer marks the end of the utterance.
        guard pcm.frameLength > 0 else {
            finishIfRendered()
            return
        }
        lock.lock()
        guard !isDone else {
            lock.unlock()
            return
        }
        var failed = false
        do {
            if file == nil {
                file = try AVAudioFile(forWriting: url, settings: pcm.format.settings,
                                       commonFormat: pcm.format.commonFormat,
                                       interleaved: pcm.format.isInterleaved)
            }
            try file?.write(from: pcm)
            hasAudio = true
        } catch {
            failed = true
        }
        lock.unlock()
        if failed { finish(succeeded: false) }
    }

    /// Ends the clip if anything was rendered; a leading empty buffer is ignored.
    private func finishIfRendered() {
        lock.lock()
        let ready = hasAudio
        lock.unlock()
        if ready { finish(succeeded: true) }
    }

    private func finish(succeeded: Bool) {
        lock.lock()
        guard !isDone else {
            lock.unlock()
            return
        }
        isDone = true
        // Releasing the file closes it, so the player reads a complete clip.
        file = nil
        lock.unlock()
        completion(succeeded)
    }

    /// Cancelled or finished: no more callbacks, no file left behind.
    func discard() {
        lock.lock()
        isDone = true
        file = nil
        lock.unlock()
        try? FileManager.default.removeItem(at: url)
    }

    /// Backup for a voice that never sends the closing empty buffer.
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.finishIfRendered()
        }
    }
}

/// Reports the end of one clip; a new object per clip, so an old callback can
/// never be mistaken for a new one.
private final class WatchClipPlayerProxy: NSObject, AVAudioPlayerDelegate, Sendable {
    private let deliver: @Sendable (Bool) -> Void

    init(deliver: @escaping @Sendable (Bool) -> Void) { self.deliver = deliver }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) { deliver(flag) }
    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) { deliver(false) }
}

/// Distinct AVAudioPlayer + delegate proxy per playback, so an old callback can never be
/// mistaken for a new strike.
@MainActor
final class WatchAVBellDriver: WatchCueBellDriving {
    var onEvent: (@MainActor @Sendable (WatchBellEvent) -> Void)?
    private var players: [UUID: (player: AVAudioPlayer, proxy: BellProxy)] = [:]

    private final class BellProxy: NSObject, AVAudioPlayerDelegate, Sendable {
        let id: UUID
        let deliver: @Sendable (WatchBellEvent) -> Void
        init(id: UUID, deliver: @escaping @Sendable (WatchBellEvent) -> Void) {
            self.id = id
            self.deliver = deliver
        }
        func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
            deliver(flag ? .finished(id) : .failed(id))
        }
        func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
            deliver(.failed(id))
        }
    }

    func start(id: UUID, kind: WatchBellKind) -> Bool {
        let name = kind == .phase ? "opening-closing-bell" : "warning-bell"
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return false }
        let proxy = BellProxy(id: id) { [weak self] event in
            Task { @MainActor in self?.onEvent?(event) }
        }
        player.delegate = proxy
        players[id] = (player, proxy)
        // Preparation happens here, after the caller holds a lease.
        player.prepareToPlay()
        guard player.play() else {
            players.removeValue(forKey: id)
            return false
        }
        return true
    }

    func stop(id: UUID) {
        players.removeValue(forKey: id)?.player.stop()
    }
}
