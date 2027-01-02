import SwiftUI
import Charts
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The Apple-Watch-style zone palette for live HR (Z1 cyan → Z5 red, neutral =
/// secondary). Lives in the app target because CadenceFeatures cannot depend on
/// SwiftUI; the zone → tint mapping itself is headless in `HRZoneTint`
/// (field-test batch 2026-08-20 issue 7).
extension Color {
    init(hrZoneTint tint: HRZoneTint) {
        switch tint {
        case .zone1: self = .cyan
        case .zone2: self = .green
        case .zone3: self = .yellow
        case .zone4: self = .orange
        case .zone5: self = .red
        case .neutral: self = .secondary
        }
    }
}

/// Semi-transparent HR-zone background bands for HR charts, plus a bold white
/// HR line. Bands follow the user's actual max HR (override, else age estimate).
struct HRZoneChart: View {
    let segments: [[(t: Double, bpm: Double)]]
    let maxHR: Double

    init(samples: [(t: Double, bpm: Double)], maxHR: Double) {
        self.segments = samples.isEmpty ? [] : [samples]
        self.maxHR = maxHR
    }

    init(segments: [[(t: Double, bpm: Double)]], maxHR: Double) {
        self.segments = segments
        self.maxHR = maxHR
    }

    var body: some View {
        let allSamples = segments.flatMap { $0 }
        let domain = HRZoneBands.domain(bpms: allSamples.map(\.bpm), maxHR: maxHR)
        Chart {
            ForEach(HRZoneBands.bands(maxHR: maxHR, domain: domain), id: \.zone) { band in
                RectangleMark(yStart: .value("Zone start", band.lower),
                              yEnd: .value("Zone end", band.upper))
                    .foregroundStyle(Color(hrZoneTint: band.tint).opacity(0.3))
            }
            ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                ForEach(Array(segment.enumerated()), id: \.offset) { _, sample in
                    LineMark(x: .value("Time", sample.t / 60),
                             y: .value("BPM", sample.bpm),
                             series: .value("Segment", index))
                        .foregroundStyle(.white)
                        .lineStyle(StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .chartLegend(.hidden)
        .chartYScale(domain: domain)
        .chartXAxisLabel("min")
    }
}

/// The shared, glanceable live-HR readout for the cardio live screens
/// (field-test batch 2026-08-20 issue 7): a very large bold, zone-colored BPM
/// with the zone and average beneath — easy to read at a glance, matching the
/// Apple Watch's color scheme. Always mounted; HR off renders a muted "—" and
/// "No heart rate yet" so the layout is stable from the first frame.
///
/// The container is `.accessibilityElement(children: .contain)` (not `.combine`)
/// so the per-metric identifiers (`<prefix>.hr`, `<prefix>.zone`, plus the avg
/// suffix's `<prefix>.avgHr`) stay individually queryable, the repo's standing
/// rule for cards that carry child identifiers.
struct LiveHRBigView: View {
    let bpm: Double?
    let zone: Int
    let avgHR: Double?
    let idPrefix: String
    var intensityProfile: CardioIntensityProfile? = nil
    /// Accessibility fallback label when no BPM has arrived yet.
    var label: String = String(localized: "Heart Rate")
    /// Shown (orange) under the BPM when the Watch feed is stale/dropped.
    var connectionNote: String? = nil

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "heart.fill")
                    .accessibilityHidden(true)
                Text(LiveHRPresenter.bpmText(bpm))
                    .monospacedDigit()
                    .accessibilityIdentifier("\(idPrefix).hr")
            }
            .cadenceFont(.title)
            .foregroundStyle(tint)

            if let connectionNote {
                Label(connectionNote, systemImage: "applewatch.slash")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.warning)
                    .accessibilityIdentifier("\(idPrefix).connectionNote")
            }

            if bpm == nil {
                Text("No heart rate yet")
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityIdentifier("\(idPrefix).zone")
            } else {
                HStack(spacing: 0) {
                    Text(LiveHRPresenter.zoneLine(zone: zone))
                        .foregroundStyle(tint)
                        .accessibilityIdentifier("\(idPrefix).zone")
                    Text(LiveHRPresenter.avgSuffix(avgHR: avgHR))
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .accessibilityIdentifier("\(idPrefix).avgHr")
                }
                .monospacedDigit()
                if let bpm, let profile = intensityProfile {
                    let classification = CardioIntensityClassifier.classify(heartRate: bpm, profile: profile)
                    Text(" · \(classification.relativeIntensity.displayName)")
                        .foregroundStyle(tint)
                        .accessibilityIdentifier("\(idPrefix).intensity")
                }
            }
        }
        // A neutral dark plate keeps every Apple-Fitness zone colour readable
        // on the interval screens' green/red/yellow phase backgrounds.
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(bpm == nil ? Color.clear : Color.black.opacity(0.55),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .cadenceFont(.bodySemibold)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityText)
        .frame(maxWidth: .infinity)
    }

    private var tint: Color {
        bpm == nil ? CadenceTheme.textSecondary : Color(hrZoneTint: HRZoneTint.tint(for: zone))
    }

    private var accessibilityText: String {
        guard let bpm else { return "\(label), no reading yet" + (connectionNote.map { ", \($0)" } ?? "") }
        var text = String(localized: "\(Int(bpm.rounded())) beats per minute, zone \(zone)")
        if let profile = intensityProfile {
            text += ", \(CardioIntensityClassifier.classify(heartRate: bpm, profile: profile).relativeIntensity.displayName.lowercased())"
        }
        if let avgHR { text += ", average \(Int(avgHR.rounded()))" }
        if let connectionNote { text += ", \(connectionNote)" }
        return text
    }
}

/// `LiveHRBigView` plus the Apple Watch reconnect note, re-evaluated every few
/// seconds so a feed that goes stale is flagged even when no new state arrives.
struct WatchAwareLiveHRBigView: View {
    @Environment(AppModel.self) private var model
    let bpm: Double?
    let zone: Int
    let avgHR: Double?
    let idPrefix: String
    var intensityProfile: CardioIntensityProfile? = nil
    var label: String = String(localized: "Heart Rate")

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            LiveHRBigView(
                bpm: bpm, zone: zone, avgHR: avgHR, idPrefix: idPrefix,
                intensityProfile: intensityProfile, label: label,
                connectionNote: LiveHRPresenter.connectionNote(
                    isAppleWatchSource: model.hrm.source == .appleWatch,
                    isSampleFresh: model.watchHRConnection.isSampleFresh(now: context.date),
                    statusText: model.watchHRStatusText))
        }
    }
}
