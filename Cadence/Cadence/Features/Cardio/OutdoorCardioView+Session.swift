import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension OutdoorCardioView {
    func requestEnd() {
        if cooldownMinutes > 0 && !cooldownDone {
            showCooldown = true
            return
        }
        Task { await end() }
    }

    func adoptParked() -> Bool {
        guard recorder == nil, let parked = model.parkedCardio.session, parked.route == .outdoor,
              let r = parked.recorder else { return false }
        _ = model.parkedCardio.take()
        recorder = r
        clock = parked.clock
        phoneSessionID = model.phoneCardio.session?.id
        return true
    }

    /// Paused dismissal minimizes: the recorder, clock and GPS route are handed
    /// to the parked store untouched. Returns whether the session was parked.
    func parkIfMinimized() -> Bool {
        guard let r = recorder, !cancelled, finishedSummary == nil,
              r.isRecording, clock.isPaused else { return false }
        return model.parkedCardio.park(ParkedCardioSession(
            route: .outdoor, type: type, recorder: r, clock: clock,
            customTitle: customTitle, goalMeters: goalMeters, captureHR: captureHR))
    }

    /// Get Ready is over (or turned off): the warm-up if one was chosen, else the workout.
    func beginAfterCountdown() {
        if warmupMinutes > 0 { showWarmup = true } else { startIfNeeded() }
    }

    func startIfNeeded() {
        guard recorder == nil else { return }
        model.location.setHighAccuracy(settings.gpsHighAccuracy)
        model.location.requestAuthorization()
        let r = CardioRecorder(location: model.location, hrm: model.hrm)
        if type == .cycle {
            BikeSensorMonitor.shared.beginRide()
            r.bikeSensors = { BikeSensorMonitor.shared.current }
            r.onEnd = { BikeSensorMonitor.shared.endRide() }
        }
        r.start(type: type)
        recorder = r
        clock = WorkoutClock(startedAt: r.startDate)
        phoneSessionID = model.beginPhoneCardio(
            type: type, route: "outdoor", start: r.startDate, profile: .outdoor,
            autoPauseEnabled: settings.lastCardioSettings.autoPause,
            context: PhoneCardioContext(recorder: r, customTitle: customTitle, goalMeters: goalMeters))
        WorkoutCues.singleStart(enabled: settings.workoutSounds)
    }

    func togglePause() {
        guard let r = recorder else { return }
        if clock.isPaused {
            guard model.phoneCardioMayResume(phoneSessionID) else { phoneTick(); return }
            clock.resume(); r.resume()
        } else {
            if let id = phoneSessionID { model.phoneCardioManualPause(id) }
            clock.pause(); r.pause()
        }
    }

    /// Reconcile first (a tick or foreground is never activity), mirror an automatic
    /// pause onto the wall clock at its original deadline, then feed real evidence.
    func phoneTick() {
        guard let r = recorder, let id = phoneSessionID else { return }
        Task {
            await model.reconcilePhoneCardio()
            if let w = model.claimAutoEnded(id) {
                onSaved(w); finishedSummary = WorkoutSummaryData.from(cardio: w); return
            }
            if let pausedAt = model.phoneCardioAutoPausedAt(id), !clock.isPaused { clock.pause(now: pausedAt) }
            if !clock.isPaused {
                model.feedPhoneCardioEvidence(distanceMeters: r.distanceMeters, bpm: r.currentBPM)
            }
        }
    }

    func end() async {
        guard let r = recorder else { dismiss(); return }
        if let id = phoneSessionID { model.endPhoneCardio(id) }
        model.stopWatchWorkout()
        WorkoutCues.endBeepSequence(enabled: settings.workoutSounds)
        clock.end()
        var summary = r.end()
        summary.customTitle = customTitle
        summary.targetDistanceMeters = goalMeters
        let profile = await cardioIntensityProfile(model: model, settings: settings)
        summary.intensityProfile = profile
        summary.intensitySummary = CardioMinuteAccumulator.summarize(
            duration: summary.movingSeconds,
            samples: summary.movingHRSamples, profile: profile)
        summary.applyEstimatedIntensity(estimatedIntensity)
        summary.metEstimate = METEstimator.cardio(type: summary.type,
                                                   duration: summary.movingSeconds)
        let saved = try? WorkoutRepository.saveRecordedCardio(summary, source: .iphone,
                                                               healthKitWorkoutUUID: nil, in: context)
        if let saved {
            let report = await model.healthBackup.enqueueAndDrain(cardio: saved)
            if let hkID = report.savedObjectIDs[saved.id] {
                saved.healthKitWorkoutUUID = hkID
                try? context.save()
            }
            onSaved(saved)
            finishedSummary = WorkoutSummaryData.from(cardio: saved)
        } else {
            dismiss()
        }
    }
}
