import SwiftUI
import WatchConnectivity
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 042 — saved strength result: duration and sets,
/// heart-rate trace, average pulse and volume, then completed exercises and
/// receipts below the fold.
struct WatchStrengthSummaryView: View {
    let model: WatchStrengthFlowModel
    let onDismiss: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @State private var sentEnd = false
    @State private var receipt = WatchSaveReceipt.make(savedOnWatch: true, pendingTransfers: 0,
                                                       phoneReachable: false, transferError: nil)
    @State private var presentation: WatchWorkoutSummaryPresentation?

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark").foregroundStyle(WatchTone.accent)
                    Text("Saved").watchBodyBold()
                        .accessibilityIdentifier("watchSummary.saved")
                }
                Text("\(model.durationText) · \(model.setCount) \(String(localized: "sets"))")
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.accent)
                    .monospacedDigit()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text("Duration \(model.durationText)")
                        + Text(verbatim: ", ") + Text("\(model.setCount) sets"))
                if let presentation {
                    if !presentation.hrSamples.isEmpty {
                        WatchLiveHeartChart(
                            samples: presentation.hrSamples,
                            profile: intensityProfile,
                            height: 86)
                    } else {
                        Text("No heart rate was recorded for this workout.")
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let avg = presentation.averageBPM, avg > 0 {
                        metricRow(String(localized: "Avg HR"),
                                  "\(Int(avg.rounded())) bpm")
                    }
                    if let volume = presentation.volumeText {
                        metricRow(String(localized: "Volume"), volume)
                    }
                    if let minutes = presentation.minutes {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Intensity")
                                .watchCaptionSemibold()
                                .foregroundStyle(WatchTone.secondary)
                            detailRow(String(localized: "Light"),
                                      CardioMinutesDisplay.zone(minutes.belowModerateMinutes))
                            detailRow(String(localized: "Moderate"),
                                      CardioMinutesDisplay.zone(minutes.moderateMinutes))
                            detailRow(String(localized: "Vigorous"),
                                      CardioMinutesDisplay.zone(minutes.vigorousMinutes))
                            detailRow(String(localized: "Cardio attr"),
                                      CardioMinutesDisplay.zone(minutes.attributedMinutes))
                        }
                    }
                    if let coverage = presentation.coverage, coverage.kind != .complete {
                        Text(coverage.text)
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("watchSummary.hrCoverage")
                    }
                    if let note = presentation.unclassifiedNote {
                        Text(note)
                            .watchCaption()
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !presentation.exercises.isEmpty {
                        ForEach(Array(presentation.exercises.enumerated()), id: \.offset) { _, exercise in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(exercise.name.localizedExerciseName)
                                    .watchBodySemibold()
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(exercise.setTexts.joined(separator: " · "))
                                    .watchCaption()
                                    .foregroundStyle(WatchTone.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(Text(exercise.name.localizedExerciseName)
                                + Text(verbatim: ", ")
                                + Text(verbatim: exercise.setTexts.joined(separator: " · ")))
                        }
                    }
                }
                if watchManager.strengthCompletionOutbox.failedRecoverably || model.completionHeartRateOmitted {
                    Text("Heart rate is saved on this watch and will retry sending to iPhone.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchSummary.hrRetained")
                }
                if case .failed = receipt.iPhone {
                    Button("Retry") { sendEnd(force: true) }
                        .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                        .accessibilityIdentifier("watchSummary.retry")
                }
                Button("Done") {
                    WatchHaptics.success()
                    sendEnd(force: false)
                    onDismiss()
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .handGestureShortcut(.primaryAction)
                .accessibilityIdentifier("watchSummary.done")
            }
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .task {
            sendEnd(force: false)
            while !Task.isCancelled {
                refreshReceipt()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .task(id: model.recordedHeartRate.count) {
            let next = await makePresentation()
            guard !Task.isCancelled else { return }
            presentation = next
        }
    }

    private var intensityProfile: CardioIntensityProfile {
        watchSettings.resolvedCardioIntensityProfile
    }

    private func makePresentation() async -> WatchWorkoutSummaryPresentation {
        let now = Date()
        let hrSamples = model.recordedHeartRate
        let durationSeconds = model.durationSeconds
        let setCount = model.setCount
        let volume = model.volume
        let unit = model.unit
        let profile = intensityProfile
        return await Task.detached(priority: .userInitiated) {
            let normalized = WatchWorkoutHistorySummary.normalized(hrSamples)
            let average = normalized.isEmpty ? nil
                : normalized.reduce(0.0) { $0 + $1.bpm } / Double(normalized.count)
            let maximum = normalized.map(\.bpm).max()
            let summary = WatchWorkoutHistorySummary(
                id: UUID(), kind: .strength, title: "", start: now.addingTimeInterval(-durationSeconds),
                end: now, hrSamples: normalized,
                averageBPM: average, maximumBPM: maximum,
                minuteSummary: WatchStrengthHRCoverage.summary(
                    samples: normalized, duration: durationSeconds, profile: profile),
                workingSetCount: setCount, totalVolumeKg: volume)
            return WatchWorkoutSummaryPresentation.make(summary: summary, unit: unit, isHistorical: false)
        }.value
    }

    private func refreshReceipt() {
        let reachable = WCSession.isSupported() && WCSession.default.activationState == .activated && WCSession.default.isReachable
        let error = watchManager.lastPhoneSyncError
        let next = WatchSaveReceipt.make(savedOnWatch: true, pendingTransfers: WatchSyncSender.pendingTransfers,
                                          phoneReachable: reachable, transferError: error)
        guard next != receipt else { return }
        receipt = next
    }

    private func sendEnd(force: Bool) {
        guard force || !sentEnd, let payload = model.endSessionPayload(completionOutbox: watchManager.strengthCompletionOutbox) else { return }
        sentEnd = true
        WatchSyncSender.send(payload)
        watchManager.strengthCompletionOutbox.flush()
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
}
