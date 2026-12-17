import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 I2 — steady cardio: a full-width centered top number with
/// its unit, pace or elapsed and laps beneath, pulse/zone with elapsed, then
/// the plan target. Quick Cardio promotes elapsed and a large centered pulse.
struct WatchCardioView: View {
    let metrics: CardioMetricsModel
    let kind: WorkoutConfigurationSpec.CardioKind
    let spec: WorkoutConfigurationSpec

    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var isQuickCardio: Bool { kind == .other }

    private var lapCount: Int {
        kind == .swim ? metrics.lapCount : metrics.manualLapCount
    }

    var body: some View {
        let presentation = WatchCardioLivePresenter.present(
            elapsed: metrics.elapsed, bpm: metrics.hrBPM, distanceMeters: metrics.distanceMeters,
            heartRateEnabled: metrics.heartRateEnabled, gpsEnabled: metrics.gpsEnabled,
            distanceUnit: metrics.distanceUnit,
            intensityProfile: watchSettings.resolvedCardioIntensityProfile
        )
        Group {
            if kind == .swim {
                swimLayout(presentation)
            } else {
                generalLayout(presentation)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 8)
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    // MARK: Swim

    private func swimLayout(_ presentation: WatchCardioLivePresentation) -> some View {
        VStack(spacing: 4) {
            if let poolLength = spec.poolLengthMeters {
                VStack(spacing: 0) {
                    Text("Laps")
                        .foregroundStyle(WatchTone.secondary)
                    Text("\(metrics.lapCount)")
                        .font(WatchType.title)
                        .monospacedDigit()
                        .accessibilityLabel(Text("\(metrics.lapCount) laps"))
                        .accessibilityIdentifier("watch.swim.laps")
                    Text("\(Int(poolLength)) m per lap")
                        .foregroundStyle(WatchTone.secondary)
                }
                .font(WatchType.caption)
            }
            WatchFittedMetric(text: metrics.distanceMeters > 0
                ? String(format: "%.0f m", metrics.distanceMeters) : "—")
                .accessibilityLabel(metrics.distanceMeters > 0
                    ? Text("Distance \(Int(metrics.distanceMeters)) meters")
                    : Text("Distance") + Text(verbatim: " —"))
                .accessibilityIdentifier("watch.cardio.distance")
            Text(presentation.elapsedText)
                .font(WatchType.body)
                .monospacedDigit()
            Text("Hold Digital Crown to unlock")
                .font(WatchType.caption)
                .foregroundStyle(WatchTone.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Everything else

    private func generalLayout(_ presentation: WatchCardioLivePresentation) -> some View {
        VStack(spacing: 4) {
            if let distance = presentation.distanceText {
                WatchFittedMetric(text: distance)
                    .accessibilityLabel(Text("Distance \(distance)"))
                    .accessibilityIdentifier("watch.cardio.distance")
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 4) {
                        paceLabel
                        Spacer(minLength: 4)
                        lapCounter
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        paceLabel
                        lapCounter
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        heartRateLine(presentation)
                        Spacer(minLength: 4)
                        elapsedLabel(presentation)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        heartRateLine(presentation)
                        elapsedLabel(presentation)
                    }
                }
                .font(WatchType.bodySemibold)
            } else {
                WatchFittedMetric(text: presentation.elapsedText)
                    .accessibilityLabel(Text("Elapsed \(presentation.elapsedText)"))
                    .accessibilityIdentifier("watch.cardio.elapsed")
                if isQuickCardio {
                    HStack(alignment: .center, spacing: 4) {
                        Spacer(minLength: 4)
                        lapCounter
                    }
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: 4) {
                            elapsedCaption
                            Spacer(minLength: 4)
                            lapCounter
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            elapsedCaption
                            lapCounter
                        }
                    }
                }
                if isQuickCardio {
                    quickHeartRate(presentation)
                } else {
                    heartRateLine(presentation)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if let intensity = presentation.relativeIntensity, intensity != .unknown {
                Text(intensity.displayName)
                    .font(WatchType.captionBold)
                    .foregroundStyle(zoneColor(presentation.hrTint))
                    .accessibilityIdentifier("watch.cardio.intensity")
            }
            if let target = WatchCardioPlanTarget.text(durationSeconds: spec.plannedDurationSeconds,
                                                       zone: spec.targetZone) {
                VStack(spacing: 3) {
                    Text(target)
                        .font(WatchType.caption)
                        .foregroundStyle(WatchTone.accent)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if !isLuminanceReduced,
                       let progress = WatchCardioPlanTarget.progress(elapsed: metrics.elapsed,
                                                                     durationSeconds: spec.plannedDurationSeconds) {
                        ProgressView(value: progress)
                            .tint(WatchTone.accent)
                            .accessibilityLabel(Text("Planned time"))
                    }
                }
                .padding(.top, 2)
                .accessibilityIdentifier("watch.cardio.planTarget")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var elapsedCaption: some View {
        Text("Elapsed")
            .font(WatchType.caption)
            .foregroundStyle(WatchTone.secondary)
    }

    private var paceLabel: some View {
        Text("Pace \(metrics.formatPace())")
            .font(WatchType.captionSemibold)
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text("Pace \(metrics.formatPace())"))
    }

    private func elapsedLabel(_ presentation: WatchCardioLivePresentation) -> some View {
        Text(presentation.elapsedText)
            .monospacedDigit()
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Text("Elapsed \(presentation.elapsedText)"))
    }

    private func heartRateLine(_ presentation: WatchCardioLivePresentation) -> some View {
        Group {
            if let bpm = presentation.bpmText, bpm != "0" {
                HStack(spacing: 3) {
                    Image(systemName: "heart.fill")
                    Text(bpm).monospacedDigit()
                    if let zone = presentation.hrZone ?? (metrics.hrZone > 0 ? metrics.hrZone : nil) {
                        Text(verbatim: "Z\(zone)")
                    }
                }
                .foregroundStyle(zoneColor(presentation.hrTint))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("\(bpm) beats per minute"))
                .accessibilityIdentifier("watch.cardio.bpm")
            }
        }
    }

    /// Quick Cardio's primary metric: a large, centered BPM + zone block.
    private func quickHeartRate(_ presentation: WatchCardioLivePresentation) -> some View {
        VStack(spacing: 0) {
            if let bpm = presentation.bpmText, bpm != "0" {
                HStack(spacing: 5) {
                    Image(systemName: "heart.fill").font(WatchType.title)
                    WatchMetricText(text: bpm)
                }
                .foregroundStyle(zoneColor(zoneTint(presentation)))
                if let zone = presentation.hrZone ?? (metrics.hrZone > 0 ? metrics.hrZone : nil) {
                    Text(verbatim: "Z\(zone) · \(CardioMath.zoneName(zone))")
                        .font(WatchType.captionBold)
                        .foregroundStyle(zoneColor(zoneTint(presentation)))
                }
            } else {
                WatchMetricText(text: "—")
                    .foregroundStyle(WatchTone.secondary)
                Text("Heart rate").font(WatchType.caption).foregroundStyle(WatchTone.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(presentation.bpmText.map { "\($0) beats per minute" } ?? "Heart rate unavailable"))
        .accessibilityIdentifier("watch.cardio.bpm")
    }

    private var lapCounter: some View {
        VStack(spacing: 0) {
            Text("\(lapCount)")
                .font(WatchType.bodyBold)
                .monospacedDigit()
            Text("Laps")
                .font(WatchType.caption)
                .foregroundStyle(WatchTone.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(lapCount) laps"))
        .accessibilityIdentifier("watch.cardio.laps")
    }

    private func zoneTint(_ presentation: WatchCardioLivePresentation) -> HRZoneTint {
        presentation.hrZone != nil ? presentation.hrTint : HRZoneTint.tint(for: metrics.hrZone)
    }

    private func zoneColor(_ tint: HRZoneTint) -> Color {
        switch tint {
        case .zone1: return .cyan
        case .zone2: return .green
        case .zone3: return .yellow
        case .zone4: return .orange
        case .zone5: return .red
        case .neutral: return WatchTone.secondary
        }
    }
}
