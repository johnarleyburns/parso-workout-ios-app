import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Bound summary content to the visible Watch width before laying out charts
/// and text. Long labels must grow vertically, never widen the scroll content.
struct WatchSummaryScrollView<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .containerRelativeFrame(.horizontal, alignment: .leading)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
    }
}

/// Keep compact metrics on one row when they fit; long translations and larger
/// text sizes put the value below its label instead of clipping either edge.
struct WatchSummaryMetricRow: View {
    let label: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                caption.fixedSize()
                Spacer(minLength: 0)
                metric.fixedSize()
            }
            VStack(alignment: .leading, spacing: 2) {
                caption.fixedSize(horizontal: false, vertical: true)
                metric.fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value))
    }

    private var caption: some View {
        Text(label).watchCaption().foregroundStyle(.secondary)
    }

    private var metric: some View {
        Text(value).watchCaptionBoldMonospaced().monospacedDigit()
    }
}

/// Shared static HR content (chart, avg/max, credit rows, coverage) for completion and history.
struct WatchSummaryHeartRateBlock: View {
    let presentation: WatchWorkoutSummaryPresentation
    let profile: CardioIntensityProfile
    var storedSummary: CardioMinuteSummary?
    var pending = false

    var body: some View {
        if presentation.showsHeartRateChart {
            VStack(alignment: .leading, spacing: 4) {
                WatchHeartRateSection(hrSamples: presentation.hrSamples, intensityProfile: profile,
                                      sessionDuration: presentation.durationSeconds, storedSummary: storedSummary)
                if let coverage = presentation.coverage {
                    let shown = pending
                        ? WatchStrengthHRCoverage.presentation(
                            summary: storedSummary, sampleCount: presentation.hrSamples.count, pending: true)
                        : coverage
                    // Silence on success: only say something when there's a
                    // problem (partial/missing coverage) worth acting on.
                    if shown.kind != .complete {
                        Text(shown.text).watchCaption().foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel(shown.accessibilityLabel)
                            .accessibilityIdentifier("watchSummary.hrCoverage")
                    }
                }
            }
        }
    }
}

/// Cladiron Watch v4 screen 078 — read-only past workout with the heart-rate
/// trace, average pulse, volume and completed exercises.
struct WatchHistoricalWorkoutSummaryView: View {
    let summary: WatchWorkoutHistorySummary
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.dismiss) private var dismiss

    private var presentation: WatchWorkoutSummaryPresentation {
        WatchWorkoutSummaryPresentation.make(summary: summary, unit: watchSettings.unit, isHistorical: true)
    }

    var body: some View {
        let p = presentation
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(heroLine(p))
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchHistory.hero")
                if p.showsHeartRateChart {
                    WatchLiveHeartChart(
                        samples: p.hrSamples,
                        profile: watchSettings.resolvedCardioIntensityProfile,
                        height: 90)
                } else {
                    Text("No heart rate was recorded for this workout.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let avg = p.averageBPM, avg > 0 {
                    metricRow(String(localized: "Avg HR"),
                              "\(Int(avg.rounded())) \(String(localized: "bpm"))")
                }
                if p.kind == .strength {
                    if let volume = p.volumeText {
                        metricRow(String(localized: "Volume"), volume)
                    }
                } else {
                    if let pace = paceText(p) {
                        metricRow(String(localized: "Pace"), pace)
                    }
                    if let laps = p.laps {
                        metricRow(String(localized: "Laps"), "\(laps)")
                    }
                }
                if let max = p.maximumBPM, max > 0 {
                    metricRow(String(localized: "Max HR"),
                              "\(Int(max.rounded())) \(String(localized: "bpm"))")
                }
                if p.kind == .strength {
                    ForEach(Array(p.exercises.enumerated()), id: \.offset) { _, exercise in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name.localizedExerciseName)
                                .watchBodySemibold()
                                .fixedSize(horizontal: false, vertical: true)
                            Text(exercise.setTexts.joined(separator: " · "))
                                .watchCaption()
                                .foregroundStyle(WatchTone.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                if let summaryMinute = summary.minuteSummary,
                   summaryMinute.zoneDurations.values.contains(where: { $0 > 0 }) {
                    Text("Time in zones")
                        .watchCaptionSemibold()
                        .foregroundStyle(WatchTone.secondary)
                        .padding(.top, 2)
                    WatchZoneBreakdownView(summary: summaryMinute)
                }
                if let minutes = p.minutes {
                    detailRow(String(localized: "Light"), CardioMinutesDisplay.zone(minutes.belowModerateMinutes))
                    detailRow(String(localized: "Moderate"), CardioMinutesDisplay.zone(minutes.moderateMinutes))
                    detailRow(String(localized: "Vigorous"), CardioMinutesDisplay.zone(minutes.vigorousMinutes))
                    detailRow(String(localized: "Cardio attr"), CardioMinutesDisplay.zone(minutes.attributedMinutes))
                }
                if let note = p.unclassifiedNote {
                    Text(note)
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchHistory.dismiss")
            }
        }
        .watchScreenTitle("History")
        .accessibilityIdentifier("watch.historySummary")
    }

    private func heroLine(_ p: WatchWorkoutSummaryPresentation) -> String {
        let duration = Self.format(p.durationSeconds)
        if p.kind == .strength {
            return String(localized: "\(duration) · \(p.workingSetCount ?? 0) \(String(localized: "sets"))")
        }
        if let meters = p.distanceMeters, meters > 0 {
            return String(localized: "\(duration) · \(distanceText(meters))")
        }
        return duration
    }

    private func distanceText(_ meters: Double) -> String {
        let unit = watchSettings.distanceUnit
        let value = unit == .miles ? meters / 1609.344 : meters / 1000
        return String(format: "%.2f %@", value, unit.abbreviation)
    }

    private func paceText(_ p: WatchWorkoutSummaryPresentation) -> String? {
        guard let meters = p.distanceMeters, meters > 0, p.durationSeconds > 0 else { return nil }
        let unit = watchSettings.distanceUnit
        let unitMeters = unit == .miles ? 1609.344 : 1000
        let seconds = p.durationSeconds / (meters / unitMeters)
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d /%@", total / 60, total % 60, unit.abbreviation)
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

    private static func format(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.down)))
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Resolves a My Workouts row to its detail, loading the stored data it needs.
struct WatchMyWorkoutDestination: View {
    let row: WatchMyWorkoutRow
    let pendingCardioCompletions: [WatchCardioCompletion]
    var onStartPlanned: ((WatchSync.TodayPlan.Session) -> Void)? = nil
    @Environment(\.modelContext) private var context
    @Environment(AppSettings.self) private var watchSettings
    @State private var summary: WatchWorkoutHistorySummary?
    @State private var loaded = false

    private var route: WatchMyWorkoutRoute { WatchMyWorkoutRoute.route(for: row) }

    var body: some View {
        Group {
            switch route {
            case .plannedDetail:
                WatchPlannedWorkoutDetailView(row: row, onStart: onStartPlanned)
            case .strengthSummary, .cardioSummary:
                if let summary {
                    WatchCompletedRouteView(row: row, summary: summary)
                } else if loaded {
                    WatchCompletedRouteView(row: row, summary: nil)
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            case .cardioFallback:
                WatchCompletedRouteView(row: row, summary: nil)
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .task(id: row.id) { await load() }
    }

    private func load() async {
        guard !loaded else { return }
        let profile = watchSettings.resolvedCardioIntensityProfile
        let pending = pendingCardioCompletions
        let route = route
        let needsLoad: Bool
        switch route {
        case .strengthSummary, .cardioSummary: needsLoad = true
        default: needsLoad = false
        }
        guard needsLoad else {
            loaded = true
            return
        }
        let container = context.container
        let value: WatchWorkoutHistorySummary? = await Task.detached(priority: .userInitiated) {
            let bg = ModelContext(container)
            switch route {
            case .strengthSummary(let id):
                let descriptor = FetchDescriptor<WorkoutSession>(
                    predicate: #Predicate { $0.id == id })
                guard let session = (try? bg.fetch(descriptor))?.first else { return nil }
                return WatchWorkoutHistorySummary.make(session: session, profile: profile)
            case .cardioSummary(let id):
                let descriptor = FetchDescriptor<WatchCardioHistoryRecord>(
                    predicate: #Predicate { $0.id == id })
                if let data = (try? bg.fetch(descriptor))?.first?.summaryData,
                   let summary = WatchWorkoutHistorySummary.decode(data) { return summary }
                return pending.first { $0.id == id }.map {
                    .make(completion: $0, profile: profile)
                }
            default:
                return nil
            }
        }.value
        guard !Task.isCancelled else { return }
        summary = value
        loaded = true
    }
}
