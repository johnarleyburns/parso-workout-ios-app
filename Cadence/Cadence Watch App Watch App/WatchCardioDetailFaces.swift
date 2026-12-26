import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Screen 049 — performance face: current pace/speed/split leads with distance,
/// pulse and elapsed beneath, and the live descriptor in accent green.
struct WatchCardioPerformanceFace: View {
    let metrics: CardioMetricsModel
    let spec: WorkoutConfigurationSpec
    let presentation: WatchCardioLivePresentation

    private var metric: (value: String, unit: String, caption: String) {
        switch metrics.kind {
        case .cycle:
            let split = WatchCardioMetricFormat.splitMetric(metrics.formatSpeed())
            return (split.value, split.unit, String(localized: "Speed · Current"))
        case .rowing:
            let split = WatchCardioMetricFormat.splitMetric(metrics.formatSplit())
            return (split.value, split.unit, String(localized: "Split · Current"))
        default:
            let split = WatchCardioMetricFormat.splitMetric(metrics.formatPace())
            let label = String(localized: "Pace · Current")
            return (split.value, WatchCardioMetricFormat.paceUnit(metrics.distanceUnit), label)
        }
    }

    private var timing: (elapsed: String, remaining: String)? {
        guard let remaining = WatchCardioPlanTarget.remaining(
            elapsed: metrics.elapsed,
            durationSeconds: spec.plannedDurationSeconds) else { return nil }
        return (WatchCardioMetricFormat.shortElapsed(metrics.elapsed),
                WatchCardioMetricFormat.shortElapsed(remaining))
    }

    private var heartRate: some View {
        WatchHeartRateNumber(bpm: presentation.bpmText ?? "—",
                             zone: presentation.hrZone ?? (metrics.hrZone > 0 ? metrics.hrZone : nil))
    }

    private var elapsed: some View {
        Text(presentation.elapsedText).monospacedDigit().lineLimit(1)
    }

    var body: some View {
        VStack(spacing: 5) {
            WatchMetricText(text: metric.value, baseSize: 42)
                .accessibilityLabel(Text("\(metric.caption) \(metric.value) \(metric.unit)"))
                .accessibilityIdentifier("watch.cardio.performance")
            HStack(spacing: 4) {
                Text(metric.unit)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                Spacer(minLength: 4)
                Text(metrics.formatDistance())
                    .watchBodySemibold()
                    .monospacedDigit()
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    heartRate
                    Spacer(minLength: 4)
                    if timing == nil { elapsed }
                }
                VStack(alignment: .leading, spacing: 2) {
                    heartRate
                    if timing == nil { elapsed }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .watchBodySemibold()
            .accessibilityElement(children: .combine)
            if let timing {
                WatchCardioTimingRow(elapsedText: timing.elapsed,
                                     remainingText: timing.remaining)
            }
            Text(metrics.splitText ?? metric.caption)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.accent)
            if let progress = spec.goalProgress(elapsed: metrics.elapsed,
                                                 distanceMeters: metrics.distanceMeters) {
                WatchLinearProgressBar(progress: progress, tint: WatchTone.accent)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

/// Screen 050 — time face: elapsed against the planned goal and remaining.
struct WatchCardioTimeFace: View {
    let metrics: CardioMetricsModel
    let spec: WorkoutConfigurationSpec

    private var goal: String {
        guard let planned = spec.plannedDurationSeconds, planned > 0 else {
            return spec.distanceGoalTitle(type: metrics.kind.cardioType, unit: metrics.distanceUnit) ?? "—"
        }
        return WatchCardioMetricFormat.shortElapsed(TimeInterval(planned))
    }

    private var remaining: String {
        guard let planned = spec.plannedDurationSeconds, planned > 0 else { return "—" }
        return WatchCardioMetricFormat.shortElapsed(max(0, Double(planned) - metrics.elapsed))
    }

    var body: some View {
        VStack(spacing: 6) {
            WatchMetricText(text: WatchCardioMetricFormat.shortElapsed(metrics.elapsed), baseSize: 42)
                .accessibilityLabel(Text("Elapsed \(WatchCardioMetricFormat.shortElapsed(metrics.elapsed))"))
                .accessibilityIdentifier("watch.cardio.time.elapsed")
            if let planned = spec.plannedDurationSeconds, planned > 0 {
                WatchCardioTimingRow(
                    elapsedText: WatchCardioMetricFormat.shortElapsed(metrics.elapsed),
                    remainingText: remaining,
                    elapsedIdentifier: "watch.cardio.time.elapsedRow",
                    remainingIdentifier: "watch.cardio.time.remaining")
            } else {
                row(Text("Remaining"), value: remaining, identifier: "watch.cardio.time.remaining")
            }
            row(Text("Goal"), value: goal, identifier: "watch.cardio.time.goal")
            Text("Elapsed time")
                .watchBodySemibold()
                .foregroundStyle(WatchTone.accent)
            if let progress = spec.goalProgress(elapsed: metrics.elapsed,
                                                 distanceMeters: metrics.distanceMeters) {
                WatchLinearProgressBar(progress: progress, tint: WatchTone.accent)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func row(_ label: Text, value: String, identifier: String) -> some View {
        HStack(spacing: 4) {
            label
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
            Spacer(minLength: 4)
            Text(value)
                .watchBodySemibold()
                .monospacedDigit()
                .foregroundStyle(WatchTone.primary)
                .accessibilityIdentifier(identifier)
        }
    }
}

/// Screen 051 — laps face: current lap, previous split and completed count.
struct WatchCardioLapsFace: View {
    let metrics: CardioMetricsModel
    let spec: WorkoutConfigurationSpec
    let lapCount: Int

    private var currentLapNumber: Int { max(1, lapCount + 1) }

    var body: some View {
        VStack(spacing: 6) {
            WatchMetricText(text: String(localized: "Lap \(currentLapNumber)"), baseSize: 42)
                .accessibilityLabel(Text("Lap \(currentLapNumber)"))
                .accessibilityIdentifier("watch.cardio.laps.currentLap")
            row(Text("Current"), value: WatchCardioMetricFormat.shortElapsed(metrics.currentLapSeconds))
            row(Text("Previous"), value: metrics.previousLapSeconds.map {
                WatchCardioMetricFormat.shortElapsed($0)
            } ?? "—")
            Text("\(lapCount) completed")
                .watchBodySemibold()
                .foregroundStyle(WatchTone.accent)
                .accessibilityIdentifier("watch.cardio.laps.completed")
            if let progress = spec.goalProgress(elapsed: metrics.elapsed,
                                                 distanceMeters: metrics.distanceMeters) {
                WatchLinearProgressBar(progress: progress, tint: WatchTone.accent)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private func row(_ label: Text, value: String) -> some View {
        HStack(spacing: 4) {
            label
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
            Spacer(minLength: 4)
            Text(value)
                .watchBodySemibold()
                .monospacedDigit()
                .foregroundStyle(WatchTone.primary)
        }
    }
}

/// Screen 053 — target face: planned zone and measured zone appear together.
struct WatchCardioTargetFace: View {
    let metrics: CardioMetricsModel
    let spec: WorkoutConfigurationSpec
    let presentation: WatchCardioLivePresentation

    private var measuredZone: Int? {
        presentation.hrZone ?? (metrics.hrZone > 0 ? metrics.hrZone : nil)
    }

    private var statusText: String {
        guard let target = spec.targetZone else { return String(localized: "No target") }
        guard let measured = measuredZone else { return String(localized: "No pulse") }
        if measured == target { return String(localized: "On target") }
        return measured < target ? String(localized: "Below target") : String(localized: "Above target")
    }

    var body: some View {
        VStack(spacing: 6) {
            if let target = spec.targetZone {
                WatchMetricText(text: String(localized: "Zone \(target)"), baseSize: 42)
                    .accessibilityIdentifier("watch.cardio.target.zone")
            } else {
                WatchMetricText(text: "—", baseSize: 42)
            }
            row(Text("Target"), value: spec.targetZone.map { String(localized: "Zone \($0)") } ?? "—")
            row(Text("Pulse"), value: presentation.bpmText ?? "—")
            Text(statusText)
                .watchBodySemibold()
                .foregroundStyle(statusColor)
                .accessibilityIdentifier("watch.cardio.target.status")
            if let progress = spec.goalProgress(elapsed: metrics.elapsed,
                                                 distanceMeters: metrics.distanceMeters) {
                WatchLinearProgressBar(progress: progress, tint: statusColor)
                    .padding(.horizontal, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var statusColor: Color {
        guard let target = spec.targetZone, let measured = measuredZone else { return WatchTone.secondary }
        return measured == target ? WatchTone.accent : WatchTone.intervals
    }

    private func row(_ label: Text, value: String) -> some View {
        HStack(spacing: 4) {
            label
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
            Spacer(minLength: 4)
            Text(value)
                .watchBodySemibold()
                .monospacedDigit()
                .foregroundStyle(WatchTone.primary)
        }
    }
}


/// Screen 052 — heart-rate face inside the live cardio page. Reads the single
/// session sensor owner; missing samples show a dash, never a stale number.
struct WatchCardioHeartFace: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var bpmText: String { LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchSettings.userAge))
    }

    private var samples: [HRSamplePoint] {
        #if DEBUG
        if WatchScreenshotSupport.isCatalogAutoLaunch || WatchScreenshotSupport.isScreenshotLaunch {
            let live = watchManager.currentHRSamplesForSummary
            if !live.isEmpty { return live }
            return WatchScreenshotData.hrSamples(duration: 754, base: 132)
        }
        #endif
        return watchManager.currentHRSamplesForSummary
    }

    var body: some View {
        VStack(spacing: 4) {
            WatchMetricText(text: bpmText, baseSize: 42)
                .foregroundStyle(heartZone == nil ? WatchTone.secondary : WatchTone.heart)
                .accessibilityLabel(Text("Heart rate \(bpmText) beats per minute"))
                .accessibilityIdentifier("watch.cardio.heart.bpm")
            Text("BPM · Zone \(heartZone.map(String.init) ?? "—")")
                .watchBodyBold()
                .foregroundStyle(WatchTone.primary)
                .accessibilityIdentifier("watch.cardio.heart.zone")
            if !isLuminanceReduced {
                WatchLiveHeartChart(
                    samples: samples,
                    profile: watchSettings.resolvedCardioIntensityProfile,
                    height: 74)
                    .padding(.horizontal, 2)
                Text(watchManager.hrSource == .bluetooth ? "Chest strap" : "Wrist sensor")
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .accessibilityIdentifier("watch.cardio.heart.sensor")
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}
