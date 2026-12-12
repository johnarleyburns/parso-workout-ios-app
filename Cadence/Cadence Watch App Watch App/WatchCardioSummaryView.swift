import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchCardioSummaryView: View {
    let summary: WatchWorkoutManager.SavedWorkoutSummary
    let metrics: CardioMetricsModel
    let lapText: String?
    let isSwim: Bool
    let onDone: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings

    var body: some View {
        WatchSummaryScrollView {
          VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(WatchType.title).foregroundStyle(.green)

            WatchCardioCompletionSummaryContent(
                summary: summary,
                profile: watchSettings.resolvedCardioIntensityProfile,
                durationLabel: String(localized: "Total")
            ) {
                if summary.distanceMeters > 0 {
                    summaryRow(String(localized: "Distance"), isSwim ? String(format: "%.0f m", summary.distanceMeters) : metrics.formatDistance())
                }
                if let laps = lapText {
                    summaryRow(String(localized: "Laps"), laps)
                }
            }

            Button("Done") { onDone() }
                .buttonStyle(.borderedProminent).tint(.green)
                .accessibilityIdentifier("watchSummary.done")
            if watchManager.phoneSyncState.isInProgress {
                Text("Syncing to iPhone…").font(WatchType.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if !watchManager.pendingCardioCompletions.isEmpty {
                Text("Will sync when iPhone is available").font(WatchType.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
          }
          .padding(.vertical, 8)
        }
    }

    private func summaryRow(_ label: String, _ value: String) -> some View {
        WatchSummaryMetricRow(label: label, value: value)
    }
}
