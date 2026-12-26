import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 054 — saved cardio result: duration and distance
/// first, heart-rate trace, average pulse and pace, then Done.
struct WatchCardioSummaryView: View {
    let summary: WatchWorkoutManager.SavedWorkoutSummary
    let metrics: CardioMetricsModel
    let lapText: String?
    let isSwim: Bool
    let onDone: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings

    private var heroLine: String {
        let duration = Self.formatDuration(summary.duration)
        let distance = distanceSummary
        return distance.isEmpty ? duration : "\(duration) · \(distance)"
    }

    private var distanceSummary: String {
        guard summary.distanceMeters > 0 else { return "" }
        if isSwim { return metrics.formatDistance() }
        let unit = metrics.distanceUnit
        if unit == .kilometers {
            return summary.distanceMeters >= 1000
                ? String(format: "%.2f km", summary.distanceMeters / 1000)
                : String(format: "%.0f m", summary.distanceMeters)
        }
        return String(format: "%.2f mi", summary.distanceMeters / 1609.344)
    }

    private var paceLine: (label: String, value: String)? {
        switch metrics.kind {
        case .cycle:
            let value = metrics.formatSpeed()
            return value == "--" ? nil : (String(localized: "Speed"), value)
        case .rowing:
            let value = metrics.formatSplit()
            return value == "--" ? nil : (String(localized: "Split"), value)
        default:
            let value = metrics.formatPace()
            return value == "--" ? nil : (String(localized: "Pace"), value)
        }
    }

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text(heroLine)
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchCardio.summary.hero")

                if !summary.hrSamples.isEmpty {
                    WatchLiveHeartChart(
                        samples: summary.hrSamples,
                        profile: watchSettings.resolvedCardioIntensityProfile,
                        height: 86)
                } else {
                    Text("No heart rate was recorded for this workout.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let avg = summary.avgHR, avg > 0 {
                    metricRow(String(localized: "Avg HR"),
                              "\(Int(avg.rounded())) \(String(localized: "bpm"))")
                }
                if let max = maximumHeartRate, max > 0 {
                    metricRow(String(localized: "Max HR"),
                              "\(Int(max.rounded())) \(String(localized: "bpm"))")
                }
                if let pace = paceLine {
                    metricRow(pace.label, pace.value)
                }
                if let elevation = metrics.elevationText {
                    metricRow(String(localized: "Elevation"), elevation)
                }
                if let laps = lapText {
                    metricRow(String(localized: "Laps"), laps)
                }

                if let stored = intensitySummary, hasZoneData(stored) {
                    Text("Time in zones")
                        .watchCaptionSemibold()
                        .foregroundStyle(WatchTone.secondary)
                        .padding(.top, 2)
                    WatchZoneBreakdownView(summary: stored)
                        .accessibilityIdentifier("watchCardio.summary.zones")
                }
                minutesDetail
                coverageDetail

                Button("Done") { onDone() }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .handGestureShortcut(.primaryAction)
                    .accessibilityIdentifier("watchSummary.done")
                if watchManager.phoneSyncState.isInProgress {
                    Text("Syncing to iPhone…")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if !watchManager.pendingCardioCompletions.isEmpty {
                    Text("Will sync when iPhone is available")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: savedTitle, showsBack: false)
    }

    private var savedTitle: String {
        switch metrics.kind {
        case .run: return String(localized: "Run saved")
        case .walk: return String(localized: "Walk saved")
        case .cycle: return String(localized: "Cycle saved")
        case .swim: return String(localized: "Swim saved")
        case .rowing: return String(localized: "Row saved")
        case .boxing: return String(localized: "Boxing saved")
        case .hiit: return String(localized: "Intervals saved")
        case .elliptical: return String(localized: "Elliptical saved")
        case .stairClimber: return String(localized: "Stairs saved")
        case .dance: return String(localized: "Dance saved")
        case .other: return String(localized: "Cardio saved")
        case .strength: return String(localized: "Workout saved")
        }
    }

    private func hasZoneData(_ summary: CardioMinuteSummary) -> Bool {
        summary.zoneDurations.values.contains { $0 > 0 }
    }

    private var profile: CardioIntensityProfile {
        watchSettings.resolvedCardioIntensityProfile
    }

    private var maximumHeartRate: Double? {
        if let stored = summary.maxHR, stored > 0 { return stored }
        return summary.hrSamples.map(\.bpm).max()
    }

    private var intensitySummary: CardioMinuteSummary? {
        WatchStrengthHRCoverage.summary(
            samples: WatchWorkoutHistorySummary.normalized(summary.hrSamples),
            duration: summary.duration,
            profile: profile)
    }

    @ViewBuilder
    private var minutesDetail: some View {
        if let stored = intensitySummary,
           let minutes = WatchCardioMinutesSummary.make(summary: stored) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Intensity")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                detailRow(String(localized: "Light"), CardioMinutesDisplay.zone(minutes.belowModerateMinutes))
                detailRow(String(localized: "Moderate"), CardioMinutesDisplay.zone(minutes.moderateMinutes))
                detailRow(String(localized: "Vigorous"), CardioMinutesDisplay.zone(minutes.vigorousMinutes))
                detailRow(String(localized: "Cardio attr"), CardioMinutesDisplay.zone(minutes.attributedMinutes))
            }
        }
    }

    @ViewBuilder
    private var coverageDetail: some View {
        if let note = WatchStrengthHRCoverage.unclassifiedNote(summary: intensitySummary) {
            Text(note)
                .watchCaption()
                .foregroundStyle(WatchTone.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("watchSummary.hrUnclassified")
        }
    }

    private func metricRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(label)
                .watchBodySemibold()
                .foregroundStyle(WatchTone.primary)
            Spacer(minLength: 4)
            Text(value)
                .watchBodySemibold()
                .monospacedDigit()
                .foregroundStyle(WatchTone.primary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value))
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .watchCaption()
                .foregroundStyle(WatchTone.secondary)
            Spacer(minLength: 4)
            Text(value)
                .watchCaptionSemibold()
                .monospacedDigit()
                .foregroundStyle(WatchTone.secondary)
        }
    }

    private static func formatDuration(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.down)))
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
        }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
