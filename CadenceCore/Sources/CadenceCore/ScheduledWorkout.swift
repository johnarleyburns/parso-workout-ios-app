import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// Locale-independent weekday numbers used by repeating schedules.
/// Values follow ISO-8601: Monday = 1 … Sunday = 7, so recurrence rules do not
/// change meaning when the device calendar or locale changes.
public enum ScheduleWeekday {
    public static func parse(_ raw: String) -> Set<Int> {
        Set(raw.split(separator: ",").compactMap { part in
            guard let value = Int(part.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...7).contains(value) else { return nil }
            return value
        })
    }

    public static func encode(_ weekdays: Set<Int>) -> String {
        weekdays.filter { (1...7).contains($0) }.sorted().map(String.init).joined(separator: ",")
    }

    public static func isoWeekday(for date: Date, calendar: Calendar = .current) -> Int {
        // Calendar weekday: Sunday = 1 … Saturday = 7.
        let weekday = calendar.component(.weekday, from: date)
        return ((weekday + 5) % 7) + 1
    }
}

/// Saved-workout storage retained for existing stores and archives. It now
/// also carries additive duration/repetition fields for the Calendar tab; old
/// rows decode with defaults and remain fully readable.
#if canImport(SwiftData)
@Model
#endif
public final class ScheduledWorkout {
    public var id: UUID = UUID()
    /// Normalized local date and time in the creator's calendar, retained for
    /// sorting and range queries. Older records may contain local midnight;
    /// those remain valid date-only schedules.
    public var scheduledDate: Date = Date()
    /// Date-only semantic value (yyyy-MM-dd) so timezone changes do not silently
    /// move a user's scheduled workout to another displayed day.
    public var scheduledDayKey: String = ""
    public var timeZoneIdentifier: String = ""
    public var title: String = "Workout"
    /// Versioned app-side snapshot of the exact reviewed Workout Plan.
    public var payloadData: Data = Data()
    public var payloadVersion: Int = 1
    public var statusRaw: String = ScheduledWorkoutStatus.scheduled.rawValue
    public var startedSessionID: UUID?
    /// Additive schedule metadata. Existing rows default to 30 minutes and no
    /// repetition, matching the legacy one-off schedule behavior.
    public var durationMinutes: Int = 30
    public var repeatWeekdaysRaw: String = ""
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var deletedAt: Date?
    public var originDevice: String = ""

    public init(id: UUID = UUID(), scheduledDate: Date = Date(),
                scheduledDayKey: String = "", timeZoneIdentifier: String = "",
                title: String = "Workout", payloadData: Data = Data(),
                payloadVersion: Int = 1,
                status: ScheduledWorkoutStatus = .scheduled,
                startedSessionID: UUID? = nil, createdAt: Date = Date(),
                updatedAt: Date = Date(), deletedAt: Date? = nil,
                originDevice: String = "",
                durationMinutes: Int = 30, repeatWeekdaysRaw: String = "") {
        self.id = id
        self.scheduledDate = scheduledDate
        self.scheduledDayKey = scheduledDayKey
        self.timeZoneIdentifier = timeZoneIdentifier
        self.title = title
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.statusRaw = status.rawValue
        self.startedSessionID = startedSessionID
        self.durationMinutes = max(1, durationMinutes)
        self.repeatWeekdaysRaw = repeatWeekdaysRaw
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
        self.originDevice = originDevice
    }

    public var repeatWeekdays: Set<Int> {
        get { ScheduleWeekday.parse(repeatWeekdaysRaw) }
        set { repeatWeekdaysRaw = ScheduleWeekday.encode(newValue) }
    }

    public var isRepeating: Bool { !repeatWeekdays.isEmpty }

    public var status: ScheduledWorkoutStatus {
        get { ScheduledWorkoutStatus(rawValue: statusRaw) ?? .scheduled }
        set { statusRaw = newValue.rawValue }
    }

    public var isVisible: Bool {
        deletedAt == nil && status != .cancelled && status != .completed
    }
}

#if !canImport(SwiftData)
extension ScheduledWorkout: Equatable, Hashable {
    public static func == (lhs: ScheduledWorkout, rhs: ScheduledWorkout) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
#endif

public enum ScheduledWorkoutStatus: String, Codable, CaseIterable, Sendable {
    case scheduled
    case started
    case completed
    case cancelled
}
