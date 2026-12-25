import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 077 — a completed history row opens this read-only
/// route; Details opens the full summary or the honest imported fallback.
struct WatchCompletedRouteView: View {
    let row: WatchMyWorkoutRow
    let summary: WatchWorkoutHistorySummary?
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.dismiss) private var dismiss
    @State private var showDetails = false

    private var presentation: WatchWorkoutSummaryPresentation? {
        summary.map { WatchWorkoutSummaryPresentation.make(summary: $0, unit: watchSettings.unit, isHistorical: true) }
    }

    private var durationSeconds: TimeInterval {
        if let presentation { return presentation.durationSeconds }
        if let seconds = row.durationSeconds { return seconds }
        return 0
    }

    var body: some View {
        WatchSummaryScrollView {
            VStack(spacing: 6) {
                WatchTitleSubtitleCard(title: row.title, subtitle: dateText)
                if let metric = metricCard {
                    WatchTitleSubtitleCard(title: metric.title, subtitle: metric.subtitle)
                }
                Button {
                    WatchHaptics.tap()
                    showDetails = true
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Details"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchCompleted.details")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchCompleted.dismiss")
            }
        }
        .watchScreenTitle("Completed")
        .accessibilityIdentifier("watchCompleted.route")
        .navigationDestination(isPresented: $showDetails) {
            if let summary {
                WatchHistoricalWorkoutSummaryView(summary: summary)
            } else {
                WatchBasicWorkoutFallbackView(row: row)
            }
        }
    }

    private var dateText: String {
        row.date?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }

    private var metricCard: (title: String, subtitle: String)? {
        let duration = Self.formatDuration(durationSeconds)
        if row.showsSetCount || presentation?.kind == .strength {
            let sets = presentation?.workingSetCount ?? row.setCount
            return (duration.isEmpty ? String(localized: "\(sets) \(String(localized: "sets"))") : duration,
                    duration.isEmpty ? "" : String(localized: "\(sets) \(String(localized: "sets"))"))
        }
        let distance = distanceText
        if duration.isEmpty && distance.isEmpty { return nil }
        return (duration.isEmpty ? distance : duration, duration.isEmpty ? "" : distance)
    }

    private var distanceText: String {
        let meters = presentation?.distanceMeters ?? row.distanceMeters ?? 0
        guard meters > 0 else { return "" }
        let unit = watchSettings.distanceUnit
        let value = unit == .miles ? meters / 1609.344 : meters / 1000
        return String(format: "%.2f %@", value, unit.abbreviation)
    }

    private static func formatDuration(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded(.down)))
        guard total > 0 else { return "" }
        if total >= 3600 {
            return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
        }
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
