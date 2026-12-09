import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension IntervalView {
    /// Persists the interval session exactly once. The recorded route/distance
    /// come from the modality recorder (when GPS is on), while the interval
    /// summary captures the completed work rounds and actual warm-up/cool-down.
    func finish(elapsedOverride: TimeInterval? = nil) async {
        guard !finished else { return }
        finished = true
        runner.end()
        cues.completed()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        model.stopWatchWorkout()
        let start = runner.clock.startedAt
        let end = Date()
        let interval = IntervalSummary.from(plan: plan, elapsed: elapsedOverride ?? runner.elapsed)
        // Real HR captured from the strap during the workout (feedback batch 5).
        let hr = HRSampling.downsample(hrSamples)
        let bpms = hr.map(\.bpm).filter { $0 > 0 }
        let avgHR = bpms.isEmpty ? nil : bpms.reduce(0, +) / Double(bpms.count)
        let recorded = recorder?.end()
        var summary = CardioWorkoutSummary(id: UUID(), type: saveType, start: start, end: end,
                                           distanceMeters: recorded?.distanceMeters,
                                           activeEnergyKcal: CardioMath.estimateCalories(
                                               type: saveType, seconds: end.timeIntervalSince(start), avgHR: avgHR),
                                           hrSamples: hr, route: recorded?.route ?? [],
                                           intervalSummary: interval)
        summary.customTitle = customTitle
        summary.targetDistanceMeters = goalMeters
        let profile = await cardioIntensityProfile(model: model, settings: settings)
        summary.intensityProfile = profile
        summary.intensitySummary = CardioMinuteAccumulator.summarize(
            duration: end.timeIntervalSince(start), samples: hr, profile: profile)
        summary.applyEstimatedIntensity(estimatedIntensity)
        summary.metEstimate = METEstimator.cardio(type: saveType, duration: end.timeIntervalSince(start))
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

extension IntervalView {
    // MARK: Colour palette (label + icon also convey meaning, NFR-2)

    @ViewBuilder
    var planNamePill: some View {
        let pill = Text(plan.name.uppercased())
            .font(.title3.weight(.heavy))
            .padding(.horizontal, 14).padding(.vertical, 6)
        if GlassFeature.isEnabled, #available(iOS 26.0, *) {
            pill.glassEffect(.regular, in: Capsule())
        } else {
            pill.background(.black.opacity(0.25), in: Capsule())
        }
    }

    var background: Color {
        // Color-blind-safe palette swaps green/red for blue/purple (decision #20);
        // meaning is also carried by the label + icon, never colour alone.
        let cb = settings.intervalColorBlind
        switch state {
        case .work: return cb ? .blue : .green
        case .warning: return .yellow
        case .imminent: return reduceMotion ? .yellow : (flashOn ? .yellow : .orange)
        case .rest: return cb ? .purple : .red
        case .neutral: return cb ? .gray : .blue
        }
    }

    var icon: String {
        switch state {
        case .work, .warning, .imminent: return "bolt.fill"
        case .rest: return "pause.circle.fill"
        case .neutral: return "figure.cooldown"
        }
    }

    var label: String {
        runner.phaseLabel.isEmpty ? String(localized: "Get Ready") : runner.phaseLabel
    }
}
