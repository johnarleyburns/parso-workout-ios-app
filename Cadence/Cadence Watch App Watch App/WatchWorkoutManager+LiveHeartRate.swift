import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

// MARK: - The heart rate shown on the Watch
//
// Every reading, from the wrist or a strap, reaches the screen and the average
// here. `LiveHeartRateFreshness` decides what is new and how old it is.

extension WatchWorkoutManager {
    /// Shows a reading and adds it to the average and maximum, once.
    func noteHeartRate(_ bpm: Double, sampleEnd: Date?, isStrap: Bool = false) {
        let now = Date()
        if liveHR.observe(bpm: bpm, sampleEnd: sampleEnd, isStrap: isStrap, now: now) {
            accumulatedHR += bpm
            hrCount += 1
            if bpm > (maxHeartRate ?? 0) { maxHeartRate = bpm }
            showHeartRate(bpm)
        } else if bpm > 0, currentBPM != nil, let sampleEnd, sampleEnd == liveHR.newestSampleEnd {
            // HealthKit can still correct the value of its newest sample.
            showHeartRate(bpm)
        }
        refreshHeartRateAge()
    }

    private func showHeartRate(_ bpm: Double) {
        if currentBPM != bpm { currentBPM = bpm }
    }

    /// Grays an old number and removes a lost one, then looks again when the
    /// next change is due.
    func refreshHeartRateAge() {
        let now = Date()
        let age = liveHR.age(now: now)
        if isHeartRateOld != (age == .old) { isHeartRateOld = age == .old }
        if age == .lost, currentBPM != nil { currentBPM = nil }
        guard heartRateAgeTimer == nil, let wait = liveHR.secondsUntilAgeChanges(now: now) else { return }
        let timer = Timer(timeInterval: max(0.1, wait), repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.heartRateAgeTimer = nil
                self?.refreshHeartRateAge()
            }
        }
        timer.tolerance = 0.5
        heartRateAgeTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    /// A workout that starts or ends keeps nothing from the one before.
    func resetLiveHeartRate() {
        heartRateAgeTimer?.invalidate()
        heartRateAgeTimer = nil
        liveHR = LiveHeartRateFreshness()
        isHeartRateOld = false
        currentBPM = nil
    }

    /// A poll is a visible physiological reading, so it must be reflected in
    /// the saved aggregate and sample history as well as the live display.
    func applyPolledHeartRate(_ bpm: Double, sampleEnd: Date? = nil) {
        guard isActive || isMonitoring, usesWristHeartRate, bpm > 0 else { return }
        noteHeartRate(bpm, sampleEnd: sampleEnd)
        recordCardioHeartRate(bpm, sampleEnd: sampleEnd)
        recordHeartRateSample(bpm, sampleEnd: sampleEnd, replacingDuplicate: true)
        relayReading(bpm, endingAt: sampleEnd)
    }
}

private struct OldHeartRateStyle: ViewModifier {
    @Environment(WatchWorkoutManager.self) private var manager: WatchWorkoutManager?

    func body(content: Content) -> some View {
        let isOld = manager?.isHeartRateOld == true
        content.grayscale(isOld ? 1 : 0).opacity(isOld ? 0.55 : 1)
    }
}

extension View {
    /// Gray while the heart rate shown has not been renewed for a while.
    func grayWhenHeartRateIsOld() -> some View { modifier(OldHeartRateStyle()) }
}
