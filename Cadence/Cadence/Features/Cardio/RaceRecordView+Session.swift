import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension RaceRecordView {
    /// Starts the sport that is up. Its clock starts with the tap, which is also
    /// when the change before it ends.
    func beginLeg() {
        guard recorder == nil, let type = race.currentType else { return }
        model.location.setHighAccuracy(settings.gpsHighAccuracy)
        let usesGPS = PhoneRaceLeg.usesGPS(type, poolLengthMeters: race.poolLengthMeters)
        let r = CardioRecorder(location: model.location, hrm: model.hrm)
        if type == .cycle {
            BikeSensorMonitor.shared.beginRide()
            r.bikeSensors = { BikeSensorMonitor.shared.current }
            r.onEnd = { BikeSensorMonitor.shared.endRide() }
        }
        r.start(type: type, usesGPS: usesGPS)
        poolLengths = 0
        recorder = r
        race.beginLeg(at: r.startDate)
        // A race never pauses itself: standing in T1 or treading water is part of it.
        phoneSessionID = model.beginPhoneCardio(
            type: type, route: "race", start: r.startDate, profile: usesGPS ? .outdoor : .timerOnly,
            autoPauseEnabled: false,
            context: PhoneCardioContext(recorder: r, multisport: race.reference))
        WorkoutCues.singleStart(enabled: settings.workoutSounds)
    }

    /// Ends the sport on screen, saves it and starts the change to the next one.
    func finishLeg() {
        guard let r = recorder else { return }
        Haptics.play(.setLogged)
        let summary = PhoneRaceLeg.finished(r.end(), of: race, poolLengths: poolLengths)
        if let id = phoneSessionID { model.endPhoneCardio(id) }
        recorder = nil
        phoneSessionID = nil
        race.finishLeg(at: summary.end, meters: summary.distanceMeters ?? 0)
        if race.isFinished {
            model.stopWatchWorkout()
            WorkoutCues.endBeepSequence(enabled: settings.workoutSounds)
        } else {
            // Keeps a fix through the change, so the next sport starts measuring at once.
            model.location.warmUp()
        }
        Task { await save(summary) }
    }

    /// Ends the race early. The sport being done is saved like the others.
    func endRace() {
        if recorder != nil { finishLeg() }
        race.end()
        model.location.stop()
        model.stopWatchWorkout()
    }

    func close() {
        model.location.stop()
        model.stopWatchWorkout()
        dismiss()
    }

    func phoneTick() {
        guard let r = recorder, phoneSessionID != nil else { return }
        Task {
            await model.reconcilePhoneCardio()
            model.feedPhoneCardioEvidence(distanceMeters: r.distanceMeters, bpm: r.currentBPM)
        }
    }

    private func save(_ recorded: CardioWorkoutSummary) async {
        var summary = recorded
        let profile = await cardioIntensityProfile(model: model, settings: settings)
        summary.intensityProfile = profile
        summary.intensitySummary = CardioMinuteAccumulator.summarize(
            duration: summary.movingSeconds, samples: summary.movingHRSamples, profile: profile)
        if let estimatedIntensity, summary.movingHRSamples.isEmpty {
            summary.intensitySummary = estimatedIntensity.minuteSummary(duration: summary.movingSeconds)
        }
        summary.metEstimate = METEstimator.cardio(type: summary.type, duration: summary.movingSeconds)
        guard let saved = try? WorkoutRepository.saveRecordedCardio(
            summary, source: .iphone, healthKitWorkoutUUID: nil, in: context) else { return }
        let report = await model.healthBackup.enqueueAndDrain(cardio: saved)
        if let healthID = report.savedObjectIDs[saved.id] {
            saved.healthKitWorkoutUUID = healthID
            try? context.save()
        }
        onSaved(saved)
    }
}
