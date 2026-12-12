import SwiftUI
import WatchConnectivity
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 F2 — saved, with receipts: each destination shows its real state (Transparency
/// HARD RULE). Strength summaries reach Apple Health from the iPhone once it has the sets, so that
/// row says so. A failed send offers Retry; Done never waits on the phone.
struct WatchStrengthSummaryView: View {
    let model: WatchStrengthFlowModel
    let onDismiss: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @State private var sentEnd = false
    @State private var receipt = WatchSaveReceipt.make(savedOnWatch: true, pendingTransfers: 0,
                                                       phoneReachable: false, transferError: nil)
    /// Building this walks the full HR series. Cache it once instead of
    /// recomputing it on every body evaluation while the page is scrolling.
    @State private var presentation: WatchWorkoutSummaryPresentation?

    var body: some View {
        WatchSummaryScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(WatchTone.accent)
                    Text("Saved").font(WatchType.bodyBold)
                        .accessibilityIdentifier("watchSummary.saved")
                }
                (Text(verbatim: "\(model.durationText) · ") + Text("\(model.setCount) sets")
                    + Text(verbatim: " · \(model.weightValue(model.volume)) \(model.unit.abbreviation)"))
                    .font(WatchType.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text("Duration \(model.durationText)") + Text(verbatim: ", ") + Text("\(model.setCount) sets"))
                if let presentation {
                WatchSummaryHeartRateBlock(presentation: presentation, profile: intensityProfile,
                                           pending: watchManager.strengthCompletionOutbox.failedRecoverably
                                               || model.completionHeartRateOmitted)
                }
                if watchManager.strengthCompletionOutbox.failedRecoverably || model.completionHeartRateOmitted {
                    Text("Heart rate is saved on this watch and will retry sending to iPhone.")
                        .font(WatchType.caption).foregroundStyle(.secondary)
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
        .task {
            if presentation == nil { presentation = makePresentation() }
            sendEnd(force: false)
            while !Task.isCancelled {
                refreshReceipt()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        // Rebuild only when a late HR chunk actually arrives, not per second.
        .onChange(of: model.recordedHeartRate.count) { _, _ in
            presentation = makePresentation()
        }
    }

    private var intensityProfile: CardioIntensityProfile {
        watchSettings.resolvedCardioIntensityProfile
    }

    /// Same presentation layer the read-only history uses. Called once, not on
    /// every body evaluation.
    private func makePresentation() -> WatchWorkoutSummaryPresentation {
        let now = Date()
        let summary = WatchWorkoutHistorySummary(
            id: UUID(), kind: .strength, title: "", start: now.addingTimeInterval(-model.durationSeconds),
            end: now, hrSamples: model.recordedHeartRate,
            minuteSummary: WatchStrengthHRCoverage.summary(
                samples: WatchWorkoutHistorySummary.normalized(model.recordedHeartRate),
                duration: model.durationSeconds, profile: intensityProfile),
            workingSetCount: model.setCount, totalVolumeKg: model.volume)
        return WatchWorkoutSummaryPresentation.make(summary: summary, unit: model.unit, isHistorical: false)
    }

    private func refreshReceipt() {
        let reachable = WCSession.isSupported() && WCSession.default.activationState == .activated && WCSession.default.isReachable
        // The WCSession delegate records real transfer failures (didFinish userInfoTransfer:error:).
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
}
