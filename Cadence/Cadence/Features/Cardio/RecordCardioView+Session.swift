import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension RecordCardioView {
    func requestEnd(_ recorder: CardioRecorder) {
        if cooldownMinutes > 0 && !cooldownDone {
            showCooldown = true
            return
        }
        Task { await endWorkout(recorder) }
    }

    /// Shows Get Ready first, unless it is turned off in Settings.
    func beginCountdown(_ type: CardioType) {
        if countsDown, settings.preWorkoutCountdown > 0 { countdownType = type } else { beginAfterCountdown(type) }
    }

    func beginAfterCountdown(_ type: CardioType) {
        if warmupMinutes > 0, initialType != nil { showWarmup = true } else { startRecorder(type) }
    }

    func beginRecorder() {
        if let t = initialType { startRecorder(t) }
    }

    func adoptParked() -> Bool {
        guard !started, let parked = model.parkedCardio.session, parked.route == .record,
              let r = parked.recorder else { return false }
        _ = model.parkedCardio.take()
        recorder = r
        started = true
        phoneSessionID = model.phoneCardio.session?.id
        return true
    }

    func phoneTick() {
        guard let r = recorder, let id = phoneSessionID else { return }
        Task {
            await model.reconcilePhoneCardio()
            if let w = model.claimAutoEnded(id) {
                onSaved(w); finishedSummary = WorkoutSummaryData.from(cardio: w); return
            }
            if !r.isPaused {
                model.feedPhoneCardioEvidence(distanceMeters: r.usesGPS ? r.distanceMeters : nil,
                                              bpm: r.currentBPM)
            }
        }
    }

    func togglePause(_ r: CardioRecorder) {
        if r.isPaused {
            guard model.phoneCardioMayResume(phoneSessionID) else { phoneTick(); return }
            r.resume()
        } else {
            if let id = phoneSessionID { model.phoneCardioManualPause(id) }
            r.pause()
        }
    }

    func parkIfMinimized() {
        guard let r = recorder, started, !cancelled, finishedSummary == nil,
              r.isRecording, r.isPaused else { return }
        model.parkedCardio.park(ParkedCardioSession(
            route: .record, type: r.type, recorder: r, tracksGPS: r.usesGPS))
    }

    func startRecorder(_ type: CardioType) {
        let r = CardioRecorder(location: model.location, hrm: model.hrm)
        r.start(type: type, usesGPS: tracksGPS)
        recorder = r
        started = true
        phoneSessionID = model.beginPhoneCardio(
            type: type, route: "record", start: r.startDate,
            profile: r.usesGPS ? .outdoor : .indoor,
            autoPauseEnabled: settings.lastCardioSettings.autoPause,
            context: PhoneCardioContext(recorder: r, customTitle: customTitle))
        WorkoutCues.singleStart(enabled: settings.workoutSounds)
    }

    var activityPicker: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                ForEach(types) { type in
                    Button {
                        beginCountdown(type)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: type.symbol)
                                .cadenceFont(.title)
                                .foregroundStyle(CadenceTheme.cardio)
                                .accessibilityHidden(true)
                            Text(type.displayName).cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                            if type.usesGPS {
                                Text("GPS").cadenceFont(.caption).foregroundStyle(CadenceTheme.textSecondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 110)
                        .background(CadenceTheme.card,
                                    in: RoundedRectangle(cornerRadius: CadenceTheme.groupedCardRadius,
                                                         style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("record.start.\(type.rawValue)")
                }
            }
            .padding(CadenceTheme.pagePaddingCompact)
        }
        .background(CadenceTheme.background.ignoresSafeArea())
    }

    func endWorkout(_ recorder: CardioRecorder) async {
        if let id = phoneSessionID { model.endPhoneCardio(id) }
        model.stopWatchWorkout()
        WorkoutCues.endBeepSequence(enabled: settings.workoutSounds)
        var summary = recorder.end()
        summary.customTitle = customTitle
        let profile = await cardioIntensityProfile(model: model, settings: settings)
        summary.intensityProfile = profile
        summary.intensitySummary = CardioMinuteAccumulator.summarize(
            duration: summary.end.timeIntervalSince(summary.start),
            samples: summary.hrSamples, profile: profile)
        summary.applyEstimatedIntensity(estimatedIntensity)
        summary.metEstimate = METEstimator.cardio(type: summary.type,
                                                   duration: summary.end.timeIntervalSince(summary.start))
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
