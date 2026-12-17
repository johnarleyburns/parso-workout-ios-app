import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 054 — saved interval/boxing result.
struct WatchIntervalSummaryView: View {
    let plan: IntervalPlan
    let type: CardioType
    let onDone: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchAppSettings

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 7) {
                Text(savedTitle)
                    .watchBodyBold()
                    .accessibilityIdentifier("watchCardio.summary.title")
                if let summary = watchManager.savedSummary {
                    Text(heroLine(summary))
                        .watchBodyBold()
                        .foregroundStyle(WatchTone.accent)
                        .fixedSize(horizontal: false, vertical: true)
                    if !summary.hrSamples.isEmpty {
                        WatchLiveHeartChart(
                            samples: summary.hrSamples,
                            profile: watchAppSettings.resolvedCardioIntensityProfile,
                            height: 86)
                    } else {
                        Text("No heart rate was recorded for this workout.")
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let avg = summary.avgHR, avg > 0 {
                        resultRow(String(localized: "Avg HR"),
                                  "\(Int(avg.rounded())) bpm")
                    }
                    if summary.distanceMeters > 0 {
                        resultRow(String(localized: "Distance"), distanceText(summary.distanceMeters))
                    }
                    if type == .boxing {
                        resultRow(String(localized: "Rounds"), "\(plan.workRounds)")
                    }
                }
                Button("Done") {
                    if let summary = watchManager.savedSummary {
                        watchManager.enqueueCardioCompletion(type: type, summary: summary)
                    }
                    watchManager.finishCardioSession(save: true)
                    onDone()
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .handGestureShortcut(.primaryAction)
                .accessibilityIdentifier("watchSummary.done")
            }
            .padding(.vertical, 4)
        }
    }

    private var savedTitle: String {
        switch type {
        case .run: return String(localized: "Run saved")
        case .walk: return String(localized: "Walk saved")
        case .cycle: return String(localized: "Cycle saved")
        case .swim: return String(localized: "Swim saved")
        case .rowing: return String(localized: "Row saved")
        case .boxing: return String(localized: "Boxing saved")
        case .hiit: return String(localized: "Intervals saved")
        case .elliptical: return String(localized: "Elliptical saved")
        case .stairClimber: return String(localized: "Stairs saved")
        case .other: return String(localized: "Cardio saved")
        }
    }

    private func heroLine(_ summary: WatchWorkoutManager.SavedWorkoutSummary) -> String {
        let duration = WatchIntervalTint.formatTime(summary.duration)
        guard summary.distanceMeters > 0 else { return duration }
        return String(localized: "\(duration) · \(distanceText(summary.distanceMeters))")
    }

    private func distanceText(_ meters: Double) -> String {
        if type == .swim { return String(format: "%.0f m", meters) }
        if watchAppSettings.distanceUnit == .kilometers {
            return meters >= 1000 ? String(format: "%.2f km", meters / 1000)
                                  : String(format: "%.0f m", meters)
        }
        return String(format: "%.2f mi", meters / 1609.344)
    }

    private func resultRow(_ label: String, _ value: String) -> some View {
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
}
