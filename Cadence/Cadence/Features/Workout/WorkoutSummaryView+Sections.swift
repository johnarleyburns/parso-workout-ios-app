import SwiftUI
import Charts
import MapKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Warm-up/cool-down, interval, heart-rate and route sections of `WorkoutSummaryView`.
extension WorkoutSummaryView {
    // MARK: Strength warm-up / cool-down (feedback batch 6)

    /// Actual warm-up / cool-down time consumed for a strength session — e.g.
    /// skipping a 10:00 cool-down at 3:00 shows 3:00.
    var warmCoolSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Warm-up & Cool-down").cadenceFont(.bodySemibold)
            VStack(alignment: .leading, spacing: 6) {
                if data.warmupSec > 0 {
                    intervalRow(String(localized: "Warm-up"), Format.duration(data.warmupSec), id: "summary.strength.warmup")
                }
                if data.cooldownSec > 0 {
                    intervalRow(String(localized: "Cool-down"), Format.duration(data.cooldownSec), id: "summary.strength.cooldown")
                }
            }
            .padding(CadenceTheme.cardInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CadenceTheme.raisedSurface,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        }
    }

    // MARK: Interval (HIIT/boxing) detail

    /// Protocol structure for an interval workout (feedback batch 4 / roadmap P5):
    /// rounds, work/rest, warm-up/cool-down, and how many rounds were completed.
    func intervalSection(_ s: IntervalSummary) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Intervals").cadenceFont(.bodySemibold)
            VStack(alignment: .leading, spacing: 6) {
                intervalRow(String(localized: "Protocol"), s.protocolName, id: "summary.interval.protocol")
                intervalRow(String(localized: "Rounds"),
                            String(localized: "completed \(s.completedRounds)/\(s.rounds)"),
                            id: "summary.interval.rounds")
                intervalRow(String(localized: "Work / Rest"),
                            "\(Format.duration(s.workSeconds)) / \(Format.duration(s.restSeconds))",
                            id: "summary.interval.workRest")
                if s.warmupSeconds > 0 {
                    intervalRow(String(localized: "Warm-up"), Format.duration(s.warmupSeconds),
                                id: "summary.interval.warmup")
                }
                if s.cooldownSeconds > 0 {
                    intervalRow(String(localized: "Cool-down"), Format.duration(s.cooldownSeconds),
                                id: "summary.interval.cooldown")
                }
            }
            .padding(CadenceTheme.cardInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CadenceTheme.raisedSurface,
                        in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        }
    }

    func intervalRow(_ title: String, _ value: String, id: String) -> some View {
        HStack {
            Text(title).cadenceFont(.body).foregroundStyle(CadenceTheme.textSecondary)
            Spacer()
            Text(value).cadenceFont(.bodySemibold).monospacedDigit()
                .accessibilityIdentifier(id)
        }
    }

    // MARK: Cardio HR chart + route

    var hrChart: some View {
        let maxHR = CardioIntensityProfile.resolved(
            userEnteredMaximumHR: settings.cardioMaximumHROverride,
            age: settings.userAge).maximumHR ?? CardioMath.defaultMaxHR(age: settings.userAge)
        let trace = HeartRateTracePresenter.make(
            samples: data.hr.map { HeartRatePoint(t: $0.t, bpm: $0.bpm) },
            maxHR: maxHR)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Heart Rate").cadenceFont(.bodySemibold)
            if trace.sampleCount == 0 {
                Text("No heart-rate samples were recorded for this workout.")
                    .cadenceFont(.body)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("summary.hrChart.empty")
            } else if let single = trace.singleSampleValue {
                Text(single)
                    .cadenceFont(.title)
                    .monospacedDigit()
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityIdentifier("summary.hrChart.single")
            } else {
                HRZoneChart(segments: trace.segments.map { segment in
                    segment.points.map { (t: $0.t, bpm: $0.bpm) }
                }, maxHR: maxHR)
                .frame(height: 180)
                .accessibilityIdentifier("summary.hrChart")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Heart rate over time")
                .accessibilityValue(hrChartAXSummary(data.hr.map(\.bpm)))
            }
        }
    }

    /// Spoken summary of an HR series for VoiceOver (the chart itself is opaque).
    func hrChartAXSummary(_ bpms: [Double]) -> String {
        WorkoutSummaryPresenter.hrChartAXSummary(bpms)
    }

    var routeMap: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Route").cadenceFont(.bodySemibold)
            Map(initialPosition: .region(routeRegion)) {
                MapPolyline(coordinates: data.route.map {
                    CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon)
                })
                .stroke(.blue, lineWidth: 4)
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .accessibilityIdentifier("summary.map")
        }
    }

    var routeRegion: MKCoordinateRegion {
        let lats = data.route.map(\.lat), lons = data.route.map(\.lon)
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0
        let minLon = lons.min() ?? 0, maxLon = lons.max() ?? 0
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2,
                                            longitude: (minLon + maxLon) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max(0.005, (maxLat - minLat) * 1.4),
                                    longitudeDelta: max(0.005, (maxLon - minLon) * 1.4))
        return MKCoordinateRegion(center: center, span: span)
    }
}
