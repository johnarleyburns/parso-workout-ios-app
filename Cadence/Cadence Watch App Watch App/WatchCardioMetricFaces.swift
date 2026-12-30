import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 047 / 049–051 / 053 — the steady-cardio live
/// page is a crown-driven stack of metric faces within one session.
enum WatchCardioFace: String, CaseIterable, Hashable, Identifiable {
    case overview
    case performance
    case time
    case laps
    case heart
    case target

    var id: String { rawValue }
}

enum WatchCardioMetricFormat {
    static func shortElapsed(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func splitMetric(_ text: String) -> (value: String, unit: String) {
        let parts = text.split(separator: " ", maxSplits: 1).map(String.init)
        return (parts.first ?? "--", parts.count > 1 ? parts[1] : "")
    }

    static func paceUnit(_ unit: DistanceUnitPreference) -> String {
        unit == .kilometers ? "min/km" : "min/mi"
    }
}

/// Screen 047 — full distance and unit with pace and laps on the next line.
struct WatchCardioOverviewFace: View {
    let metrics: CardioMetricsModel
    let kind: WorkoutConfigurationSpec.CardioKind
    let spec: WorkoutConfigurationSpec
    let presentation: WatchCardioLivePresentation
    /// The laps face shows its laps in place of elevation, sensors and target.
    var showsExtras = true

    private var lapCount: Int {
        kind == .swim ? metrics.lapCount : metrics.manualLapCount
    }

    private var isQuickCardio: Bool { kind == .other }

    private var timing: (elapsed: String, remaining: String)? {
        guard let remaining = WatchCardioPlanTarget.remaining(
            elapsed: metrics.elapsed,
            durationSeconds: spec.plannedDurationSeconds) else { return nil }
        return (WatchCardioMetricFormat.shortElapsed(metrics.elapsed),
                WatchCardioMetricFormat.shortElapsed(remaining))
    }

    var body: some View {
        Group {
            if kind == .swim {
                swimLayout
            } else {
                generalLayout
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var swimLayout: some View {
        VStack(spacing: 5) {
            WatchFittedMetric(text: metrics.formatDistance())
                .accessibilityLabel(Text("Distance \(metrics.formatDistance())"))
                .accessibilityIdentifier("watch.cardio.distance")
            metricRow(Text("Lengths"), value: "\(metrics.lapCount)")
            if let pool = spec.poolLengthMeters {
                metricRow(Text("Pool"), value: WatchSwimSetup.poolName(pool))
            }
            if metrics.distanceMeters > 0 { metricRow(Text("Pace"), value: metrics.formatPace()) }
            if let timing {
                WatchCardioTimingRow(elapsedText: timing.elapsed,
                                     remainingText: timing.remaining)
            } else {
                Text("\(Int(metrics.elapsed / 60)) min elapsed")
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.accent)
                    .accessibilityIdentifier("watch.cardio.elapsed")
            }
            if let progress = spec.goalProgress(elapsed: metrics.elapsed,
                                                 distanceMeters: metrics.distanceMeters) {
                WatchLinearProgressBar(progress: progress, tint: WatchTone.accent)
                    .padding(.horizontal, 4)
            }
        }
    }

    private var generalLayout: some View {
        VStack(spacing: 5) {
            if let distance = presentation.distanceText {
                WatchFittedMetric(text: distance)
                    .accessibilityLabel(Text("Distance \(distance)"))
                    .accessibilityIdentifier("watch.cardio.distance")
            } else {
                WatchFittedMetric(text: WatchCardioMetricFormat.shortElapsed(metrics.elapsed))
                    .accessibilityLabel(Text("Elapsed \(presentation.elapsedText)"))
                    .accessibilityIdentifier("watch.cardio.elapsed")
            }

            if presentation.distanceText != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        paceLabel
                        Spacer(minLength: 4)
                        lapCounter
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        paceLabel
                        lapCounter
                    }
                }
                heartRateAndTime
            } else {
                HStack(spacing: 4) {
                    paceLabel
                    Spacer(minLength: 4)
                    lapCounter
                }
                if isQuickCardio {
                    quickHeartRate
                } else {
                    heartRateAndTime
                }
            }

            if let timing {
                WatchCardioTimingRow(elapsedText: timing.elapsed,
                                     remainingText: timing.remaining)
            } else if isQuickCardio {
                elapsedLabel
                    .watchBody()
                    .foregroundStyle(WatchTone.secondary)
            }
            if showsExtras {
                if let elevation = metrics.elevationText {
                    Text(verbatim: elevation).watchBodySemibold().monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text("Elevation") + Text(verbatim: " " + elevation))
                        .accessibilityIdentifier("watch.cardio.elevation")
                }
                if let sensors = metrics.sensorText {
                    Text(verbatim: sensors).watchBodySemibold().monospacedDigit().foregroundStyle(WatchTone.cardio)
                        .accessibilityIdentifier("watch.cardio.sensors")
                }
                targetLine
            }
        }
    }

    @ViewBuilder
    private var targetLine: some View {
        let distanceGoal = spec.distanceGoalTitle(type: metrics.kind.cardioType, unit: metrics.distanceUnit)
        let plan = WatchCardioPlanTarget.text(durationSeconds: spec.plannedDurationSeconds, zone: spec.targetZone)
        let target = [distanceGoal, plan].compactMap { $0 }.joined(separator: " · ")
        if !target.isEmpty {
            VStack(spacing: 3) {
                Text(target)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.accent)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let progress = spec.goalProgress(elapsed: metrics.elapsed,
                                                 distanceMeters: metrics.distanceMeters) {
                    WatchLinearProgressBar(progress: progress, tint: WatchTone.accent)
                        .padding(.horizontal, 4)
                        .accessibilityLabel(Text("Goal"))
                }
            }
            .padding(.top, 1)
            .accessibilityIdentifier("watch.cardio.planTarget")
        }
    }

    private var paceLabel: some View {
        Text(metrics.kind == .rowing ? metrics.formatSplit()
             : metrics.kind == .cycle ? metrics.formatSpeed()
             : metrics.formatPace())
            .watchBodySemibold()
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text("Pace \(metrics.formatPace())"))
    }

    private var elapsedLabel: some View {
        Text(presentation.elapsedText)
            .watchBodySemibold()
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text("Elapsed \(presentation.elapsedText)"))
    }

    private var lapCounter: some View {
        Text("\(lapCount) laps")
            .watchBodySemibold()
            .monospacedDigit()
            .foregroundStyle(WatchTone.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(lapCount) laps"))
            .accessibilityIdentifier("watch.cardio.laps")
    }

    /// The time moves below the heart rate when both do not fit side by side.
    private var heartRateAndTime: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                heartRateLine
                Spacer(minLength: 4)
                if timing == nil { elapsedLabel }
            }
            VStack(alignment: .leading, spacing: 2) {
                heartRateLine
                if timing == nil { elapsedLabel }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var heartRateLine: some View {
        Group {
            if let bpm = presentation.bpmText, bpm != "0" {
                WatchHeartRateNumber(bpm: bpm, zone: presentation.hrZone ?? (metrics.hrZone > 0 ? metrics.hrZone : nil))
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("\(bpm) beats per minute"))
                .accessibilityIdentifier("watch.cardio.bpm")
            } else if !isQuickCardio {
                HStack(spacing: 3) {
                    Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
                    Text(verbatim: "—")
                }
                .watchBodySemibold()
                .accessibilityIdentifier("watch.cardio.bpm")
            }
        }
    }

    private var quickHeartRate: some View {
        VStack(spacing: 0) {
            if let bpm = presentation.bpmText, bpm != "0" {
                HStack(spacing: 5) {
                    Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
                    WatchMetricText(text: bpm, baseSize: 40)
                }
                if let zone = presentation.hrZone ?? (metrics.hrZone > 0 ? metrics.hrZone : nil) {
                    Text(verbatim: "Z\(zone) · \(CardioMath.zoneName(zone))")
                        .watchCaptionSemibold()
                        .foregroundStyle(WatchTone.heart)
                }
            } else {
                WatchMetricText(text: "—", baseSize: 36)
                    .foregroundStyle(WatchTone.secondary)
            }
        }
        .grayWhenHeartRateIsOld()
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("watch.cardio.bpm")
    }

    private func metricRow(_ label: Text, value: String) -> some View {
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

/// Heart and beats per minute on one line. Three digits never wrap or get cut:
/// whatever stands beside them gives way.
struct WatchHeartRateNumber: View {
    let bpm: String
    let zone: Int?

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
            Text(verbatim: bpm).monospacedDigit()
            if let zone { Text(verbatim: "Z\(zone)") }
        }
        .lineLimit(1)
        .fixedSize()
        .grayWhenHeartRateIsOld()
    }
}
