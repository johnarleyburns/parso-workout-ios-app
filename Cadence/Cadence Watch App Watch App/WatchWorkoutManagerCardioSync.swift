import Foundation
import WatchConnectivity
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

extension WatchWorkoutManager {
    private static let pendingCardioKey = "watch.pendingCardioCompletions"

    static func loadPendingCardioCompletions() -> [WatchCardioCompletion] {
        guard let data = UserDefaults.standard.data(forKey: pendingCardioKey),
              let values = try? JSONDecoder().decode([WatchCardioCompletion].self, from: data) else { return [] }
        return values
    }

    func enqueueCardioCompletion(type: CardioType, title: String? = nil,
                                 summary: SavedWorkoutSummary, endedAt: Date? = nil,
                                 ignoringSessionStart: Bool = false) {
        // The workout ended when End was pressed, not when the summary was closed.
        let endedAt = endedAt ?? summary.endedAt
        let timing = WatchCardioTiming(cardioSessionStart: ignoringSessionStart ? nil : cardioSessionStart,
                                       measuredDuration: summary.duration, endedAt: endedAt)
        let id = UUID()
        let completion = WatchCardioCompletion(
            id: id, type: type, title: title, start: timing.start,
            end: timing.end, distanceMeters: summary.distanceMeters,
            hrSamples: summary.hrSamples,
            avgHeartRate: summary.avgHR, maxHeartRate: summary.maxHR,
            gpsEnabled: gpsEnabled,
            swimmingLapCount: activeSwimSpec?.poolLengthMeters != nil ? autoLapCount : nil,
            poolLengthMeters: activeSwimSpec?.poolLengthMeters,
            scheduledWorkoutID: activeScheduledOccurrence?.scheduledWorkoutID,
            scheduledOccurrenceDayKey: activeScheduledOccurrence?.occurrenceDayKey,
            detail: activityDetail(for: summary, endedAt: timing.end), hasRoute: queueRoute(for: id))
        guard !pendingCardioCompletions.contains(where: { $0.id == completion.id }) else { return }
        pendingCardioCompletions.append(completion)
        persistPendingCardioCompletions()
        // Recorded before transport: a disconnected or retrying state shows the
        // same contribution as a connected one.
        recordCardioCompletionOverlay(completion)
        flushPendingCardioCompletions()
    }

    private func persistPendingCardioCompletions() {
        if let data = try? JSONEncoder().encode(pendingCardioCompletions) {
            UserDefaults.standard.set(data, forKey: Self.pendingCardioKey)
        }
    }

    func flushPendingCardioCompletions() {
        guard let session = wcSession, session.activationState == .activated else { return }
        for completion in pendingCardioCompletions {
            guard let data = try? completion.encoded() else { continue }
            guard data.count <= WatchCardioCompletion.largestMessage else {
                sendAsFile(data, id: completion.id.uuidString, over: session)
                continue
            }
            session.transferUserInfo(["action": "cardio_completion", "payload": data])
        }
        flushPendingRoutes()
        if !pendingCardioCompletions.isEmpty { phoneSyncState = .syncing(Date()) }
    }

    private static func completionFile(_ id: String) -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("cardio-\(id).json")
    }

    private func sendAsFile(_ data: Data, id: String, over session: WCSession) {
        let key = WatchCardioCompletion.fileMetadataKey
        guard !session.outstandingFileTransfers.contains(where: { $0.file.metadata?[key] as? String == id }) else { return }
        let url = Self.completionFile(id)
        guard (try? data.write(to: url, options: .atomic)) != nil else { return }
        session.transferFile(url, metadata: [key: id])
    }

    func acknowledgeCardioCompletion(_ id: UUID) {
        try? FileManager.default.removeItem(at: Self.completionFile(id.uuidString))
        pendingCardioCompletions.removeAll { $0.id == id }
        persistPendingCardioCompletions()
        acknowledgeWeekOverlay(id: id)
        lastPhoneSyncError = nil
        lastPhoneSyncAt = Date()
        UserDefaults.standard.set(lastPhoneSyncAt, forKey: "watch.lastPhoneSyncAt")
        phoneSyncState = .synced(lastPhoneSyncAt!)
    }

    /// History deletion from the Watch: remove the local pending completion (if
    /// any) without claiming the phone acknowledged a completed workout.
    func discardPendingCardioCompletion(_ id: UUID) {
        pendingCardioCompletions.removeAll { $0.id == id }
        persistPendingCardioCompletions()
        acknowledgeWeekOverlay(id: id)
    }
}
