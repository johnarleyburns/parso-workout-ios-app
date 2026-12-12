import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 I2 — steady cardio: a big-number stack (distance and pace when there is GPS,
/// otherwise time), heart rate with its zone and the elapsed time, and the plan's target
/// underneath. Always On keeps the numbers and drops the tint.
///
/// Quick Cardio ("Other") has no distance/pace hero, so its heart rate and zone are promoted to
/// the large centered block used elsewhere; every non-swim page also shows the lap counter.
struct WatchCardioView: View {
    let metrics: CardioMetricsModel
    let kind: WorkoutConfigurationSpec.CardioKind
    let spec: WorkoutConfigurationSpec

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(AppSettings.self) private var watchSettings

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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.horizontal, 6)
        .background(isLuminanceReduced || !presentation.showsHeartRate
                    ? Color.clear : zoneColor(presentation.hrTint).opacity(0.12))
    }

    // MARK: Swim

    private func swimLayout(_ presentation: WatchCardioLivePresentation) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let poolLength = spec.poolLengthMeters {
                Text("Laps").font(WatchType.caption)
                bigNumber("\(metrics.lapCount)", role: .metric)
                    .accessibilityLabel(Text("\(metrics.lapCount) laps"))
                    .accessibilityIdentifier("watch.swim.laps")
                Text("\(Int(poolLength)) m per lap").font(WatchType.caption).foregroundStyle(.secondary)
            }
            bigNumber(String(format: "%.0f m", metrics.distanceMeters), role: .metric)
                .accessibilityLabel(Text("Distance \(Int(metrics.distanceMeters)) meters"))
                .accessibilityIdentifier("watch.cardio.distance")
            Text(presentation.elapsedText).monospacedDigit().font(WatchType.body)
            Text("Hold Digital Crown to unlock").font(WatchType.caption).foregroundStyle(.secondary)
        }
    }

    // MARK: Everything else

    private func generalLayout(_ presentation: WatchCardioLivePresentation) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 6) {
                if let distance = presentation.distanceText {
                    VStack(alignment: .leading, spacing: 0) {
                        bigNumber(distance, role: .metric)
                            .accessibilityLabel(Text("Distance \(distance)"))
                            .accessibilityIdentifier("watch.cardio.distance")
                        bigNumber(metrics.formatPace(), role: .title)
                            .accessibilityLabel(Text("Pace \(metrics.formatPace())"))
                    }
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        bigNumber(presentation.elapsedText, role: .metric)
                            .accessibilityLabel(Text("Elapsed time \(presentation.elapsedText)"))
                        Text("Elapsed").font(WatchType.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 4)
                lapCounter
            }

            if isQuickCardio {
                Spacer(minLength: 2)
                quickHeartRate(presentation)
                Spacer(minLength: 2)
            } else {
                HStack(spacing: 4) {
                    heartRateLine(presentation)
                    Spacer(minLength: 4)
                    if presentation.distanceText != nil {
                        Text(presentation.elapsedText).monospacedDigit()
                            .accessibilityLabel(Text("Elapsed time \(presentation.elapsedText)"))
                    }
                }
                .font(WatchType.bodySemibold)
            }

            if let intensity = presentation.relativeIntensity, intensity != .unknown {
                Text(intensity.displayName)
                    .font(WatchType.captionBold)
                    .foregroundStyle(zoneColor(presentation.hrTint))
                    .accessibilityIdentifier("watch.cardio.intensity")
            }
            if let target = WatchCardioPlanTarget.text(durationSeconds: spec.plannedDurationSeconds, zone: spec.targetZone) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(target).font(WatchType.caption).foregroundStyle(WatchTone.accent)
                    if let progress = WatchCardioPlanTarget.progress(elapsed: metrics.elapsed,
                                                                     durationSeconds: spec.plannedDurationSeconds) {
                        ProgressView(value: progress).tint(WatchTone.accent)
                            .accessibilityLabel(Text("Planned time"))
                    }
                }
                .padding(.top, 2)
                .accessibilityIdentifier("watch.cardio.planTarget")
            }
        }
    }

    private func heartRateLine(_ presentation: WatchCardioLivePresentation) -> some View {
        Group {
            if let bpm = presentation.bpmText {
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
            if let bpm = presentation.bpmText {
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
                    .foregroundStyle(.secondary)
                Text("Heart rate").font(WatchType.caption).foregroundStyle(.secondary)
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
            Text("Laps").font(WatchType.caption).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(lapCount) laps"))
        .accessibilityIdentifier("watch.cardio.laps")
    }

    private enum NumberRole { case metric, title }

    private func bigNumber(_ text: String, role: NumberRole) -> some View {
        Group {
            if role == .metric {
                WatchMetricText(text: text)
            } else {
                Text(text).font(WatchType.title.monospacedDigit())
            }
        }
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
        case .neutral: return .secondary
        }
    }
}
