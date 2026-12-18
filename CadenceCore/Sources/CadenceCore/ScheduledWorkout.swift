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

/// Calendar-day helpers shared by schedule rules, occurrence expansion, and
/// store provenance. Day keys are locale-independent `yyyy-MM-dd` values in
/// the schedule's stored timezone.
public enum ScheduleDayKey {
    public static func calendar(timeZoneIdentifier: String,
                                base: Calendar = .current) -> Calendar {
        var working = base
        if let zone = TimeZone(identifier: timeZoneIdentifier) {
            working.timeZone = zone
        }
        return working
    }

    public static func format(_ date: Date, timeZoneIdentifier: String = "",
                              calendar: Calendar = .current) -> String {
        let working = Self.calendar(timeZoneIdentifier: timeZoneIdentifier, base: calendar)
        let parts = working.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d",
                      parts.year ?? 1, parts.month ?? 1, parts.day ?? 1)
    }

    public static func isValid(_ raw: String) -> Bool {
        let parts = raw.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...9999).contains(year), (1...12).contains(month), (1...31).contains(day)
        else { return false }
        return String(format: "%04d-%02d-%02d", year, month, day) == raw
    }

    public static func date(from raw: String, timeZoneIdentifier: String = "",
                            calendar: Calendar = .current) -> Date? {
        guard isValid(raw) else { return nil }
        let parts = raw.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let working = Self.calendar(timeZoneIdentifier: timeZoneIdentifier, base: calendar)
        var components = DateComponents()
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        components.hour = 0
        components.minute = 0
        components.second = 0
        components.timeZone = working.timeZone
        return working.date(from: components)
    }

    public static func date(dayKey: String, timeFrom anchor: Date,
                            timeZoneIdentifier: String = "",
                            calendar: Calendar = .current) -> Date? {
        guard isValid(dayKey) else { return nil }
        let working = Self.calendar(timeZoneIdentifier: timeZoneIdentifier, base: calendar)
        let parts = dayKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let time = working.dateComponents([.hour, .minute, .second], from: anchor)
        var components = DateComponents()
        components.year = parts[0]
        components.month = parts[1]
        components.day = parts[2]
        components.hour = time.hour
        components.minute = time.minute
        components.second = time.second
        components.timeZone = working.timeZone
        return working.date(from: components)
    }
}

/// Stable identity of the reusable routine/workout definition a schedule
/// points at. The schedule also keeps its own frozen payload snapshot, so
/// editing or deleting the routine never prevents an occurrence from starting.
public enum RoutineReferenceKind: String, Codable, CaseIterable, Sendable {
    case strengthBuiltIn
    case strengthCustom
    case yogaBuiltIn
    case yogaCustom
    case cardio
    case personalized
    case interval
}

public struct RoutineReference: Codable, Hashable, Sendable {
    public var kind: RoutineReferenceKind
    public var identifier: String

    public init(kind: RoutineReferenceKind, identifier: String) {
        self.kind = kind
        self.identifier = identifier
    }
}

/// Per-occurrence lifecycle and exception state. Keyed by the original local
/// day key of the occurrence so moving or completing one day never mutates the
/// repeating rule or future occurrences.
public enum ScheduleOccurrenceStatus: String, Codable, CaseIterable, Sendable {
    case scheduled
    case started
    case completed
    case skipped
    case rescheduled
    case cancelled
}

public struct ScheduleOccurrenceOverride: Codable, Equatable, Identifiable, Sendable {
    public var occurrenceDayKey: String
    public var status: ScheduleOccurrenceStatus
    public var sessionID: UUID?
    public var rescheduledDate: Date?
    public var rescheduledDayKey: String?
    public var updatedAt: Date

    public var id: String { occurrenceDayKey }

    public init(occurrenceDayKey: String,
                status: ScheduleOccurrenceStatus = .scheduled,
                sessionID: UUID? = nil,
                rescheduledDate: Date? = nil,
                rescheduledDayKey: String? = nil,
                updatedAt: Date = Date()) {
        self.occurrenceDayKey = occurrenceDayKey
        self.status = status
        self.sessionID = sessionID
        self.rescheduledDate = rescheduledDate
        self.rescheduledDayKey = rescheduledDayKey
        self.updatedAt = updatedAt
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
    /// Additive separation metadata. Empty on legacy rows; read paths derive a
    /// reference from the frozen payload without rewriting the row.
    public var routineKindRaw: String = ""
    public var routineIdentifier: String = ""
    /// Inclusive last local day key for a repeat rule; empty = no end.
    public var repeatEndDayKey: String = ""
    /// Encoded `[ScheduleOccurrenceOverride]` sorted by original day key.
    public var occurrenceStatesData: Data = Data()

    public init(id: UUID = UUID(), scheduledDate: Date = Date(),
                scheduledDayKey: String = "", timeZoneIdentifier: String = "",
                title: String = "Workout", payloadData: Data = Data(),
                payloadVersion: Int = 1,
                status: ScheduledWorkoutStatus = .scheduled,
                startedSessionID: UUID? = nil, createdAt: Date = Date(),
                updatedAt: Date = Date(), deletedAt: Date? = nil,
                originDevice: String = "",
                durationMinutes: Int = 30, repeatWeekdaysRaw: String = "",
                routineReference: RoutineReference? = nil,
                repeatEndDayKey: String = "",
                occurrenceOverrides: [ScheduleOccurrenceOverride] = []) {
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
        self.routineKindRaw = routineReference?.kind.rawValue ?? ""
        self.routineIdentifier = routineReference?.identifier ?? ""
        self.repeatEndDayKey = repeatEndDayKey
        self.occurrenceStatesData = Self.encodeOccurrenceOverrides(occurrenceOverrides)
    }

    private static func encodeOccurrenceOverrides(_ overrides: [ScheduleOccurrenceOverride]) -> Data {
        guard !overrides.isEmpty else { return Data() }
        let sorted = overrides.sorted { $0.occurrenceDayKey < $1.occurrenceDayKey }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(sorted)) ?? Data()
    }

    public var routineReference: RoutineReference? {
        get {
            guard let kind = RoutineReferenceKind(rawValue: routineKindRaw),
                  !routineIdentifier.isEmpty else { return nil }
            return RoutineReference(kind: kind, identifier: routineIdentifier)
        }
        set {
            routineKindRaw = newValue?.kind.rawValue ?? ""
            routineIdentifier = newValue?.identifier ?? ""
        }
    }

    public var occurrenceOverrides: [ScheduleOccurrenceOverride] {
        get {
            guard !occurrenceStatesData.isEmpty else { return [] }
            return (try? JSONDecoder().decode([ScheduleOccurrenceOverride].self,
                                              from: occurrenceStatesData)) ?? []
        }
        set {
            occurrenceStatesData = Self.encodeOccurrenceOverrides(newValue)
        }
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
        guard deletedAt == nil, status != .cancelled else { return false }
        // Legacy repeating rows may carry a row-level `completed` status from
        // before occurrence state existed; that must not hide future repeats.
        if repeatWeekdays.isEmpty && status == .completed { return false }
        return true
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
