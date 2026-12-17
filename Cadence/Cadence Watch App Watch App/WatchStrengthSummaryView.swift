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
                    .font(WatchType.bodySemibold).foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(Text("Duration \(model.durationText)")
                        + Text(verbatim: ", ") + Text("\(model.setCount) sets")
                        + Text(verbatim: ", ")
                        + Text(verbatim: "\(model.weightValue(model.volume)) \(model.unit.abbreviation)"))
                if let presentation {
                WatchSummaryHeartRateBlock(presentation: presentation, profile: intensityProfile,
                                           pending: watchManager.strengthCompletionOutbox.failedRecoverably
                                               || model.completionHeartRateOmitted)
                }
                if watchManager.strengthCompletionOutbox.failedRecoverably || model.completionHeartRateOmitted {
                    Text("Heart rate is saved on this watch and will retry sending to iPhone.")
                        .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("watchSummary.hrRetained")
                }
                if let presentation, !presentation.exercises.isEmpty {
                    ForEach(Array(presentation.exercises.enumerated()), id: \.offset) { _, exercise in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name.localizedExerciseName)
                                .fontWeight(.semibold)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(exercise.setTexts.joined(separator: " · "))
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
        // Rebuild only when the HR series changes (including the initial load),
        // never per receipt tick. The HR walk and presentation build run off
        // the main actor so the summary appears without a hitch.
        .task(id: model.recordedHeartRate.count) {
            let next = await makePresentation()
            guard !Task.isCancelled else { return }
            presentation = next
        }
    }

    private var intensityProfile: CardioIntensityProfile {
        watchSettings.resolvedCardioIntensityProfile
    }

    /// Same presentation layer the read-only history uses. Built once per HR
    /// change on a background task, not on every body evaluation.
    private func makePresentation() async -> WatchWorkoutSummaryPresentation {
        let now = Date()
        let hrSamples = model.recordedHeartRate
        let durationSeconds = model.durationSeconds
        let setCount = model.setCount
        let volume = model.volume
        let unit = model.unit
        let profile = intensityProfile
        return await Task.detached(priority: .userInitiated) {
            let summary = WatchWorkoutHistorySummary(
                id: UUID(), kind: .strength, title: "", start: now.addingTimeInterval(-durationSeconds),
                end: now, hrSamples: hrSamples,
                minuteSummary: WatchStrengthHRCoverage.summary(
                    samples: WatchWorkoutHistorySummary.normalized(hrSamples),
                    duration: durationSeconds, profile: profile),
                workingSetCount: setCount, totalVolumeKg: volume)
            return WatchWorkoutSummaryPresentation.make(summary: summary, unit: unit, isHistorical: false)
        }.value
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
