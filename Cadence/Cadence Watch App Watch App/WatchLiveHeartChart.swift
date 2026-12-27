import SwiftUI
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Compact live heart-rate trace with the same zone bands used by summaries.
struct WatchLiveHeartChart: View {
    let samples: [HRSamplePoint]
    let profile: CardioIntensityProfile
    var height: CGFloat = 76

    private var zoneMaxHR: Double {
        profile.maximumHR ?? CardioMath.defaultMaxHR(age: 30)
    }

    private func zoneColor(_ tint: HRZoneTint) -> Color {
        switch tint {
        case .zone1: .cyan
        case .zone2: .green
        case .zone3: .yellow
        case .zone4: .orange
        case .zone5: .red
        case .neutral: .secondary
        }
    }

    var body: some View {
        let presentation = WatchCardioSummaryPresenter.present(hrSamples: samples)
        let domain = HRZoneBands.domain(bpms: samples.map(\.bpm), maxHR: zoneMaxHR)
        Chart {
            ForEach(HRZoneBands.bands(maxHR: zoneMaxHR, domain: domain), id: \.zone) { band in
                RectangleMark(yStart: .value("Zone start", band.lower),
                              yEnd: .value("Zone end", band.upper))
                    .foregroundStyle(zoneColor(band.tint).opacity(0.28))
            }
            ForEach(Array(presentation.hrSamples.enumerated()), id: \.offset) { _, sample in
                LineMark(x: .value("Elapsed", sample.t), y: .value("BPM", sample.bpm))
                    .foregroundStyle(.white)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)
            }
        }
        .chartYScale(domain: domain)
        .chartXAxis(.hidden)
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 2)) { value in
                AxisValueLabel()
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(height: height)
        .accessibilityLabel(Text("Heart rate graph"))
    }
}

/// The graph of a running workout. Drawing it is by far the most work on the live
/// screen, so it is redrawn every few seconds and not with every heartbeat;
/// otherwise taps and spoken cues wait behind it.
struct WatchLiveHeartTrace: View {
    var isShowing = true
    let height: CGFloat
    @Environment(WatchWorkoutManager.self) private var manager
    @Environment(AppSettings.self) private var settings
    @State private var samples: [HRSamplePoint] = []

    var body: some View {
        WatchLiveHeartChart(samples: samples, profile: settings.resolvedCardioIntensityProfile, height: height)
            .task(id: isShowing) {
                while isShowing, !Task.isCancelled {
                    samples = current
                    try? await Task.sleep(for: .seconds(5))
                }
            }
    }

    private var current: [HRSamplePoint] {
        #if DEBUG
        if WatchScreenshotSupport.isCatalogAutoLaunch || WatchScreenshotSupport.isScreenshotLaunch {
            let live = manager.currentHRSamplesForSummary
            return live.isEmpty ? WatchScreenshotData.hrSamples(duration: 754, base: 132) : live
        }
        #endif
        return manager.currentHRSamplesForSummary
    }
}

/// Time spent in each heart zone, shown below the trace (screen 132). Values
/// are raw whole minutes (no unit or seconds) so they fit beside the bars.
struct WatchZoneBreakdownView: View {
    let summary: CardioMinuteSummary

    var body: some View {
        let zones: [(String, TimeInterval, Color)] = [
            ("Z1", summary.zoneDurations[.z1] ?? 0, .cyan),
            ("Z2", summary.zoneDurations[.z2] ?? 0, .green),
            ("Z3", summary.zoneDurations[.z3] ?? 0, .yellow),
            ("Z4", summary.zoneDurations[.z4] ?? 0, .orange),
            ("Z5", summary.zoneDurations[.z5] ?? 0, .red),
        ]
        let maxSeconds = max(1, zones.map(\.1).max() ?? 1)
        VStack(spacing: 4) {
            ForEach(Array(zones.enumerated()), id: \.offset) { _, zone in
                HStack(spacing: 5) {
                    Text(zone.0)
                        .watchCaptionBold()
                        .foregroundStyle(zone.2)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(minWidth: 26, alignment: .leading)
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.14))
                            Capsule().fill(zone.2)
                                .frame(width: max(4, proxy.size.width * CGFloat(zone.1 / maxSeconds)))
                        }
                    }
                    .frame(height: 5)
                    Text(WatchZoneBreakdownPresentation.label(seconds: zone.1))
                        .watchCaptionSemiboldMonospaced()
                        .foregroundStyle(WatchTone.primary)
                        .lineLimit(1)
                        .frame(width: 26, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
