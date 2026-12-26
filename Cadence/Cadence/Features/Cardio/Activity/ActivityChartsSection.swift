import Charts
import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Pace (or speed) and height along the route, on the same distance axis.
struct ActivityChartsSection: View {
    let analysis: ActivityAnalysis
    let type: CardioType
    let unit: DistanceUnitPreference

    private var length: Double { DistanceFormat.unitMeters(unit) }

    var body: some View {
        if analysis.pace.count > 2 {
            Section {
                if type == .cycle { speedChart } else { paceChart }
            } header: {
                type == .cycle ? Text("Speed") : Text("Pace")
            }
        }
        if analysis.elevation.count > 2 {
            Section("Elevation") { elevationChart }
        }
    }

    /// Faster is higher, as runners expect.
    private var paceChart: some View {
        let values = analysis.pace.map { $0.value * length / 1_000 / 60 }
        // One stop for a photo must not flatten the rest of the line.
        let slowest = min(values.max() ?? 1, (values.sorted()[values.count / 2]) * 1.6)
        return Chart(analysis.pace) { point in
            LineMark(x: .value("Distance", point.distanceMeters / length),
                     y: .value("Pace", -min(slowest, point.value * length / 1_000 / 60)))
                .foregroundStyle(CadenceTheme.pace)
                .interpolationMethod(.monotone)
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                if let minutes = value.as(Double.self) {
                    AxisValueLabel { Text(verbatim: Format.duration(-minutes * 60)).monospacedDigit() }
                }
            }
        }
        .modifier(ActivityChartFrame(label: Text("Pace over distance"),
                                     summary: DistanceFormat.pace(secPerKm: analysis.pace.map(\.value).min(), unit: unit),
                                     identifier: "cardioDetail.paceChart"))
    }

    private var speedChart: some View {
        Chart(analysis.pace) { point in
            LineMark(x: .value("Distance", point.distanceMeters / length),
                     y: .value("Speed", 1_000 / point.value * 3_600 / length))
                .foregroundStyle(CadenceTheme.pace)
                .interpolationMethod(.monotone)
        }
        .modifier(ActivityChartFrame(label: Text("Speed over distance"),
                                     summary: DistanceFormat.speed(secPerKm: analysis.pace.map(\.value).min(), unit: unit),
                                     identifier: "cardioDetail.speedChart"))
    }

    private var elevationChart: some View {
        let scale = unit == .miles ? DistanceFormat.metersPerFoot : 1
        let lowest = (analysis.elevation.map(\.value).min() ?? 0) / scale
        return Chart(analysis.elevation) { point in
            AreaMark(x: .value("Distance", point.distanceMeters / length),
                     yStart: .value("Lowest", lowest), yEnd: .value("Height", point.value / scale))
                .foregroundStyle(CadenceTheme.distance.opacity(0.35))
                .interpolationMethod(.monotone)
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .modifier(ActivityChartFrame(
            label: Text("Height over distance"),
            summary: ElevationChange(gain: analysis.climbMeters ?? 0, loss: analysis.descentMeters).text(unit: unit),
            identifier: "cardioDetail.elevationChart"))
    }
}

private struct ActivityChartFrame: ViewModifier {
    let label: Text
    let summary: String
    let identifier: String

    func body(content: Content) -> some View {
        content
            .frame(height: 150)
            .padding(.vertical, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(Text(verbatim: summary))
            .accessibilityIdentifier(identifier)
    }
}
