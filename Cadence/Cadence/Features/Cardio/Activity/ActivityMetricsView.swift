import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// The figures at the top of an activity page.
struct ActivityMetricsView: View {
    let metrics: [ActivityMetric]
    let type: CardioType

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 12)], alignment: .leading, spacing: 12) {
            ForEach(metrics) { metric in
                VStack(alignment: .leading, spacing: 4) {
                    title(metric.kind)
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                    Text(verbatim: metric.value)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(CadenceTheme.raisedSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("activity.metric.\(metric.kind.rawValue)")
            }
        }
    }

    private func title(_ kind: ActivityMetric.Kind) -> Text {
        switch kind {
        case .distance: return Text("Distance")
        case .movingTime: return Text("Moving time")
        case .elapsedTime: return Text("Total time")
        case .rate: return type == .cycle ? Text("Avg speed") : Text("Avg pace")
        case .climb: return Text("Elevation")
        case .averageHR: return Text("Avg HR")
        case .maximumHR: return Text("Max HR")
        case .cadence: return Text("Avg cadence")
        case .power: return Text("Avg power")
        case .laps: return Text(String(localized: "activity.laps", defaultValue: "Laps"))
        }
    }
}

/// Every kilometer or mile with its pace, climb and heart rate.
struct ActivitySplitsSection: View {
    let splits: [RouteSplit]
    let type: CardioType
    let unit: DistanceUnitPreference

    var body: some View {
        let fastest = ActivityPresentation.fastestPace(splits)
        Section("Splits") {
            ForEach(splits) { split in
                row(split, fraction: ActivityPresentation.barFraction(split, fastest: fastest))
            }
        }
        .accessibilityIdentifier("cardioDetail.splits")
    }

    private func row(_ split: RouteSplit, fraction: Double) -> some View {
        let label = ActivityPresentation.splitLabel(split, unit: unit)
        let rate = DistanceFormat.rate(secPerKm: split.secondsPerKilometer, type: type, unit: unit)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "\(label) \(unit.abbreviation)")
                    .foregroundStyle(CadenceTheme.textSecondary)
                Spacer(minLength: 8)
                if let climb = ActivityPresentation.climbLabel(split.elevationChangeMeters, unit: unit) {
                    Text(verbatim: climb).foregroundStyle(CadenceTheme.textSecondary)
                }
                if let bpm = split.averageHeartRate {
                    Text(verbatim: "♥ \(Int(bpm.rounded()))").foregroundStyle(CadenceTheme.heartRate)
                }
                Text(verbatim: rate).cadenceFont(.bodySemibold)
            }
            .monospacedDigit()
            GeometryReader { proxy in
                Capsule().fill(CadenceTheme.pace.opacity(split.isPartial ? 0.4 : 0.8))
                    .frame(width: proxy.size.width * fraction)
            }
            .frame(height: 5)
            .accessibilityHidden(true)
        }
        .cadenceFont(.body)
        .accessibilityElement(children: .combine)
    }
}

struct ActivityLapsSection: View {
    let laps: [CardioLap]
    let type: CardioType
    let unit: DistanceUnitPreference

    var body: some View {
        Section(String(localized: "activity.laps", defaultValue: "Laps")) {
            ForEach(Array(laps.enumerated()), id: \.offset) { index, lap in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("Lap \(index + 1)").foregroundStyle(CadenceTheme.textSecondary)
                    Spacer(minLength: 8)
                    if lap.distanceMeters > 0 {
                        Text(verbatim: Format.distance(lap.distanceMeters, unit: unit))
                        Text(verbatim: DistanceFormat.rate(
                            secPerKm: CardioMath.paceSecPerKm(distanceMeters: lap.distanceMeters, seconds: lap.activeSeconds),
                            type: type, unit: unit))
                            .foregroundStyle(CadenceTheme.textSecondary)
                    }
                    Text(verbatim: Format.duration(lap.activeSeconds)).cadenceFont(.bodySemibold)
                }
                .cadenceFont(.body)
                .monospacedDigit()
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("cardioDetail.laps")
    }
}

/// This run's own fastest kilometer, mile, 5K and so on.
struct ActivityBestEffortsSection: View {
    let efforts: [String: TimeInterval]

    var body: some View {
        Section("Best efforts in this run") {
            ForEach(BestEffortDistance.allCases) { distance in
                if let seconds = efforts[distance.rawValue] {
                    HStack {
                        Text(verbatim: ActivityPresentation.bestEffortName(distance))
                            .foregroundStyle(CadenceTheme.textSecondary)
                        Spacer(minLength: 8)
                        Text(verbatim: Format.duration(seconds)).cadenceFont(.bodySemibold).monospacedDigit()
                    }
                    .cadenceFont(.body)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .accessibilityIdentifier("cardioDetail.bestEfforts")
    }
}
