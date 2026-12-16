import Foundation
import CadenceCore

/// Additive property-list keys that carry a scheduled occurrence's identity
/// from the Watch Today plan through Watch start and completion payloads.
public enum WatchScheduledOccurrenceTransportKey {
    public static let scheduledWorkoutID = "scheduled_workout_id"
    public static let occurrenceDayKey = "scheduled_occurrence_day_key"
}

/// Watch-side provenance for one user-scheduled occurrence. The original day
/// key survives rescheduling, so completion always targets the occurrence the
/// user actually started even when it was moved to another day.
public struct WatchScheduledOccurrenceProvenance: Codable, Equatable, Sendable {
    public let scheduledWorkoutID: UUID
    public let occurrenceDayKey: String?

    public init(scheduledWorkoutID: UUID, occurrenceDayKey: String?) {
        self.scheduledWorkoutID = scheduledWorkoutID
        let trimmed = occurrenceDayKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.occurrenceDayKey = ScheduleDayKey.isValid(trimmed) ? trimmed : nil
    }

    public init?(session: WatchSync.TodayPlan.Session) {
        guard session.isUserScheduled, let scheduledWorkoutID = session.scheduledWorkoutID else {
            return nil
        }
        self.init(scheduledWorkoutID: scheduledWorkoutID,
                  occurrenceDayKey: session.occurrenceDayKey)
    }

    public init?(workoutSession: WorkoutSession) {
        guard let scheduledWorkoutID = workoutSession.scheduledWorkoutID else { return nil }
        self.init(scheduledWorkoutID: scheduledWorkoutID,
                  occurrenceDayKey: workoutSession.scheduledOccurrenceDayKey)
    }

    public init?(userInfo: [String: Any]) {
        guard let rawID = userInfo[WatchScheduledOccurrenceTransportKey.scheduledWorkoutID] as? String,
              let scheduledWorkoutID = UUID(uuidString: rawID) else { return nil }
        self.init(scheduledWorkoutID: scheduledWorkoutID,
                  occurrenceDayKey: userInfo[WatchScheduledOccurrenceTransportKey.occurrenceDayKey] as? String)
    }

    public var userInfoFields: [String: Any] {
        var fields: [String: Any] = [
            WatchScheduledOccurrenceTransportKey.scheduledWorkoutID: scheduledWorkoutID.uuidString,
        ]
        if let occurrenceDayKey {
            fields[WatchScheduledOccurrenceTransportKey.occurrenceDayKey] = occurrenceDayKey
        }
        return fields
    }

    public func encoded() -> Data? {
        try? JSONEncoder().encode(self)
    }

    public static func decode(_ data: Data) -> Self? {
        try? JSONDecoder().decode(Self.self, from: data)
    }
}
