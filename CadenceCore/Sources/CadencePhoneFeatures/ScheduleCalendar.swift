import CadenceCore
import Foundation
#if canImport(SwiftData)
import SwiftData
#endif

/// Pure schedule defaults shared by every routine/plan/cardio setup surface.
public enum ScheduledWorkoutDefaults {
    public static let presetMinutes: [Int] = [15, 30, 45, 60]
    public static let fallbackMinutes = 30

    /// Which duration pill is selected initially. An estimate chooses the
    /// custom pill (showing the estimated minutes); without an estimate the
    /// fallback 30-minute preset is selected. Existing schedules keep a preset
    /// selection only when their stored minutes match a preset.
    public enum DurationChoice: Equatable, Sendable {
        case preset(Int)
        case custom
    }

    public static func durationChoice(estimate: Int?,
                                      existingMinutes: Int? = nil) -> DurationChoice {
        if let existingMinutes, existingMinutes > 0 {
            return presetMinutes.contains(existingMinutes)
                ? .preset(existingMinutes) : .custom
        }
        if let estimate, estimate > 0 { return .custom }
        return .preset(fallbackMinutes)
    }

    /// Rounds to the nearest quarter hour (:00, :15, :30, :45). Half-way
    /// values round up.
    public static func roundedToNearestQuarterHour(_ date: Date,
                                                   calendar: Calendar = .current) -> Date {
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second],
                                            from: date)
        let hour = parts.hour ?? 0
        let minute = parts.minute ?? 0
        let second = parts.second ?? 0
        let secondsIntoHour = minute * 60 + second
        let quarter: Double = 15 * 60
        let rounded = Int((Double(secondsIntoHour) / quarter).rounded()) * 15 * 60
        let hourStart = DateComponents(year: parts.year, month: parts.month, day: parts.day,
                                       hour: hour, minute: 0, second: 0)
        let base = calendar.date(from: hourStart) ?? date
        return calendar.date(byAdding: .second, value: rounded, to: base) ?? date
    }

    /// Default schedule start time: now rounded to the nearest 15 minutes.
    public static func defaultDate(now: Date = Date(),
                                   calendar: Calendar = .current) -> Date {
        roundedToNearestQuarterHour(now, calendar: calendar)
    }

    /// Initial end date shown when the user opts into an optional repeat end.
    public static func defaultRepeatEndDate(from start: Date,
                                            calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 30, to: start) ?? start
    }

    /// Uses the workout estimate when one is available; otherwise falls back to
    /// a sensible 30-minute session.
    public static func minutes(estimate: Int?) -> Int {
        guard let estimate, estimate > 0 else { return fallbackMinutes }
        return estimate
    }

    /// Yoga routines carry a planned hold duration in seconds. Rounded up so a
    /// 61-second routine is not silently scheduled for less than a minute.
    public static func yogaMinutes(plannedDurationSeconds: Int) -> Int {
        guard plannedDurationSeconds > 0 else { return fallbackMinutes }
        return max(1, Int(ceil(Double(plannedDurationSeconds) / 60.0)))
    }

    /// Cardio interval estimates use the shared interval plan duration. Manual
    /// steady cardio falls back to 30 minutes unless the setup supplies a
    /// suggested duration.
    public static func cardioMinutes(intervalPlan: IntervalPlan?) -> Int {
        guard let plan = intervalPlan, plan.totalDuration > 0 else { return fallbackMinutes }
        return max(1, Int((plan.totalDuration / 60).rounded()))
    }

    /// Parses the minutes override. Only positive whole minutes are accepted.
    public static func minutes(fromText text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), value > 0 else { return nil }
        return value
    }
}

/// Loading/stability policy for Home's Recommended for You card. The card
/// must show its spinner until Home's activity projection has settled, and an
/// already-visible recommendation for the same context key is never replaced
/// by a startup recomputation.
public enum HomeRecommendationLoadingPolicy {
    public static func canGenerate(activitySettled: Bool) -> Bool {
        activitySettled
    }

    public static func shouldGenerate(current: HomeRecommendation?,
                                      contextKey: String?,
                                      newContextKey: String,
                                      activitySettled: Bool) -> Bool {
        guard activitySettled else { return false }
        if current != nil, contextKey == newContextKey { return false }
        return contextKey != newContextKey
    }
}

/// One displayed month in the Calendar tab, independent of SwiftUI state.
public struct CalendarMonth: Equatable, Hashable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    public init(containing date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month], from: date)
        self.year = parts.year ?? 1
        self.month = parts.month ?? 1
    }

    public func monthStart(calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: 1))
            ?? Date(timeIntervalSince1970: 0)
    }

    public func monthInterval(calendar: Calendar = .current) -> DateInterval {
        let start = monthStart(calendar: calendar)
        let end = calendar.date(byAdding: .month, value: 1, to: start)
            ?? start.addingTimeInterval(32 * 86_400)
        return DateInterval(start: start, end: end)
    }

    public func previous(calendar: Calendar = .current) -> CalendarMonth {
        let start = monthStart(calendar: calendar)
        let moved = calendar.date(byAdding: .month, value: -1, to: start) ?? start
        return CalendarMonth(containing: moved, calendar: calendar)
    }

    public func next(calendar: Calendar = .current) -> CalendarMonth {
        let start = monthStart(calendar: calendar)
        let moved = calendar.date(byAdding: .month, value: 1, to: start) ?? start
        return CalendarMonth(containing: moved, calendar: calendar)
    }

    public func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        let parts = calendar.dateComponents([.year, .month], from: date)
        return parts.year == year && parts.month == month
    }

    public func title(calendar: Calendar = .current, locale: Locale = .current) -> String {
        let start = monthStart(calendar: calendar)
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
        return formatter.string(from: start)
    }

    /// Always six rows (42 days), starting on the calendar's first weekday.
    public func dates(calendar: Calendar = .current) -> [Date] {
        let first = monthStart(calendar: calendar)
        let weekday = calendar.component(.weekday, from: first)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        let gridStart = calendar.date(byAdding: .day, value: -offset, to: first) ?? first
        return (0..<42).compactMap { day in
            calendar.date(byAdding: .day, value: day, to: gridStart)
        }
    }

    /// Rotated weekday symbols matching `dates` columns.
    public func weekdaySymbols(calendar: Calendar = .current, locale: Locale = .current) -> [String] {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        let symbols = formatter.veryShortStandaloneWeekdaySymbols ?? ["S", "M", "T", "W", "T", "F", "S"]
        let firstIndex = max(0, calendar.firstWeekday - 1)
        return Array(symbols[firstIndex...]) + Array(symbols[..<firstIndex])
    }
}

/// Immutable snapshot of one ScheduledWorkout row for occurrence expansion.
public struct ScheduledWorkoutSnapshot: Equatable, Sendable {
    public let id: UUID
    public let scheduledDate: Date
    public let title: String
    public let durationMinutes: Int
    public let repeatWeekdays: Set<Int>
    public let status: ScheduledWorkoutStatus
    public let isDeleted: Bool
    public let routineReference: RoutineReference?
    public let timeZoneIdentifier: String
    public let scheduledDayKey: String
    public let repeatEndDayKey: String
    public let occurrenceOverrides: [ScheduleOccurrenceOverride]

    public init(id: UUID, scheduledDate: Date, title: String,
                durationMinutes: Int = 30, repeatWeekdays: Set<Int> = [],
                status: ScheduledWorkoutStatus = .scheduled,
                isDeleted: Bool = false,
                routineReference: RoutineReference? = nil,
                timeZoneIdentifier: String = "",
                scheduledDayKey: String = "",
                repeatEndDayKey: String = "",
                occurrenceOverrides: [ScheduleOccurrenceOverride] = []) {
        self.id = id
        self.scheduledDate = scheduledDate
        self.title = title
        self.durationMinutes = max(1, durationMinutes)
        self.repeatWeekdays = repeatWeekdays.filter { (1...7).contains($0) }
        self.status = status
        self.isDeleted = isDeleted
        self.routineReference = routineReference
        self.timeZoneIdentifier = timeZoneIdentifier
        self.scheduledDayKey = scheduledDayKey
        self.repeatEndDayKey = ScheduleDayKey.isValid(repeatEndDayKey)
            ? repeatEndDayKey : ""
        self.occurrenceOverrides = occurrenceOverrides
    }

    public var isVisible: Bool {
        guard !isDeleted, status != .cancelled else { return false }
        // Legacy repeating rows may carry a row-level completed status from
        // before per-occurrence state existed; future repeats remain visible.
        if repeatWeekdays.isEmpty && status == .completed { return false }
        return true
    }
}

#if canImport(SwiftData)
public extension ScheduledWorkoutSnapshot {
    init(record: ScheduledWorkout) {
        let timeZone = record.timeZoneIdentifier
        let dayKey = record.scheduledDayKey.isEmpty
            ? ScheduleDayKey.format(record.scheduledDate,
                                    timeZoneIdentifier: timeZone)
            : record.scheduledDayKey
        let reference = record.routineReference
            ?? RoutineReferenceResolver.reference(payloadData: record.payloadData,
                                                  payloadVersion: record.payloadVersion)
        self.init(id: record.id,
                  scheduledDate: record.scheduledDate,
                  title: record.title,
                  durationMinutes: record.durationMinutes,
                  repeatWeekdays: record.repeatWeekdays,
                  status: record.status,
                  isDeleted: record.deletedAt != nil,
                  routineReference: reference,
                  timeZoneIdentifier: timeZone,
                  scheduledDayKey: dayKey,
                  repeatEndDayKey: record.repeatEndDayKey,
                  occurrenceOverrides: record.occurrenceOverrides)
    }
}
#endif

public struct ScheduledWorkoutOccurrence: Identifiable, Equatable, Sendable {
    public let id: String
    public let recordID: UUID
    public let date: Date
    public let title: String
    public let durationMinutes: Int
    public let isRepeating: Bool
    /// Original local day key of the occurrence (stable across rescheduling).
    public let occurrenceDayKey: String
    public let status: ScheduleOccurrenceStatus
    public let routineReference: RoutineReference?
    public let sessionID: UUID?

    public init(recordID: UUID, date: Date, title: String,
                durationMinutes: Int, isRepeating: Bool,
                occurrenceDayKey: String = "",
                status: ScheduleOccurrenceStatus = .scheduled,
                routineReference: RoutineReference? = nil,
                sessionID: UUID? = nil) {
        self.recordID = recordID
        self.date = date
        self.title = title
        self.durationMinutes = max(1, durationMinutes)
        self.isRepeating = isRepeating
        self.occurrenceDayKey = occurrenceDayKey
        self.status = status
        self.routineReference = routineReference
        self.sessionID = sessionID
        self.id = "\(recordID.uuidString)-\(Int(date.timeIntervalSince1970))"
    }

    public var canSkipOccurrence: Bool {
        status == .scheduled || status == .started
    }

    public var canRestoreOccurrence: Bool {
        status == .skipped || status == .rescheduled
    }
}

/// Expands stored schedules (one-off and repeating) into Calendar occurrences,
/// honoring the schedule's stored timezone/day key, optional repeat end day,
/// and per-occurrence edits/exceptions.
public enum ScheduledWorkoutOccurrencePresenter {
    public static func occurrences(of snapshot: ScheduledWorkoutSnapshot,
                                   from start: Date, to end: Date,
                                   calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        guard snapshot.isVisible, start < end else { return [] }
        let working = ScheduleDayKey.calendar(
            timeZoneIdentifier: snapshot.timeZoneIdentifier, base: calendar)
        let anchorDayKey = snapshot.scheduledDayKey.isEmpty
            ? ScheduleDayKey.format(snapshot.scheduledDate,
                                    timeZoneIdentifier: snapshot.timeZoneIdentifier,
                                    calendar: calendar)
            : snapshot.scheduledDayKey
        let endKey = snapshot.repeatEndDayKey
        var overridesByDay: [String: ScheduleOccurrenceOverride] = [:]
        for override in snapshot.occurrenceOverrides {
            overridesByDay[override.occurrenceDayKey] = override
        }

        func makeOccurrence(date: Date, isRepeating: Bool, dayKey: String,
                            status: ScheduleOccurrenceStatus,
                            override: ScheduleOccurrenceOverride?)
        -> ScheduledWorkoutOccurrence {
            ScheduledWorkoutOccurrence(
                recordID: snapshot.id,
                date: date,
                title: snapshot.title,
                durationMinutes: snapshot.durationMinutes,
                isRepeating: isRepeating,
                occurrenceDayKey: dayKey,
                status: status,
                routineReference: snapshot.routineReference,
                sessionID: override?.sessionID)
        }

        if snapshot.repeatWeekdays.isEmpty {
            let override = overridesByDay[anchorDayKey]
            if let override {
                switch override.status {
                case .skipped, .cancelled, .completed:
                    return []
                case .rescheduled, .scheduled, .started:
                    if let moved = override.rescheduledDate {
                        guard moved >= start, moved < end else { return [] }
                        return [makeOccurrence(date: moved, isRepeating: false,
                                               dayKey: anchorDayKey, status: override.status,
                                               override: override)]
                    }
                    if override.status == .rescheduled { return [] }
                }
            }
            let date = snapshot.scheduledDate
            guard date >= start, date < end else { return [] }
            return [makeOccurrence(date: date, isRepeating: false,
                                   dayKey: anchorDayKey,
                                   status: override?.status ?? .scheduled,
                                   override: override)]
        }

        var result: [ScheduledWorkoutOccurrence] = []
        let anchorDay = ScheduleDayKey.date(
            from: anchorDayKey,
            timeZoneIdentifier: snapshot.timeZoneIdentifier,
            calendar: calendar)
            ?? working.startOfDay(for: snapshot.scheduledDate)
        let startDay = working.startOfDay(for: start)
        var day = max(anchorDay, startDay)
        let time = working.dateComponents([.hour, .minute, .second],
                                           from: snapshot.scheduledDate)
        var guardCount = 0
        while day < end, guardCount < 4000 {
            guardCount += 1
            let dayKey = ScheduleDayKey.format(
                day, timeZoneIdentifier: snapshot.timeZoneIdentifier,
                calendar: calendar)
            if !endKey.isEmpty && dayKey > endKey { break }
            let weekday = ScheduleWeekday.isoWeekday(for: day, calendar: working)
            if snapshot.repeatWeekdays.contains(weekday) && dayKey >= anchorDayKey {
                var comps = working.dateComponents([.year, .month, .day], from: day)
                comps.hour = time.hour
                comps.minute = time.minute
                comps.second = time.second
                comps.timeZone = working.timeZone
                if let occurrenceDate = working.date(from: comps),
                   occurrenceDate >= start, occurrenceDate < end,
                   occurrenceDate >= snapshot.scheduledDate {
                    let override = overridesByDay[dayKey]
                    let status = override?.status ?? .scheduled
                    switch status {
                    case .skipped, .cancelled, .completed, .rescheduled:
                        break
                    case .scheduled, .started:
                        // A moved occurrence is emitted from the retained
                        // reschedule override below so it stays on its new day.
                        if override?.rescheduledDate != nil { break }
                        result.append(makeOccurrence(
                            date: occurrenceDate, isRepeating: true,
                            dayKey: dayKey, status: status, override: override))
                    }
                }
            }
            guard let next = working.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }

        // A moved occurrence may live in a different query range from its
        // original day and keeps its status while preserving the moved date.
        for override in snapshot.occurrenceOverrides {
            guard let moved = override.rescheduledDate else { continue }
            switch override.status {
            case .skipped, .cancelled, .completed:
                continue
            case .scheduled, .started, .rescheduled:
                break
            }
            guard moved >= start, moved < end else { continue }
            let originalKey = override.occurrenceDayKey
            guard originalKey >= anchorDayKey else { continue }
            if !endKey.isEmpty && originalKey > endKey { continue }
            guard let originalDay = ScheduleDayKey.date(
                from: originalKey,
                timeZoneIdentifier: snapshot.timeZoneIdentifier,
                calendar: calendar) else { continue }
            let weekday = ScheduleWeekday.isoWeekday(for: originalDay, calendar: working)
            guard snapshot.repeatWeekdays.contains(weekday) else { continue }
            if result.contains(where: { $0.occurrenceDayKey == originalKey }) { continue }
            result.append(makeOccurrence(date: moved, isRepeating: true,
                                         dayKey: originalKey, status: override.status,
                                         override: override))
        }
        return result.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.id < $1.id
        }
    }

    /// Skipped occurrences are omitted from normal visible results, but remain
    /// available to management surfaces so the user can restore them.
    public static func skippedOccurrences(of snapshot: ScheduledWorkoutSnapshot,
                                          from start: Date, to end: Date,
                                          calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        guard snapshot.isVisible, start < end else { return [] }
        let working = ScheduleDayKey.calendar(
            timeZoneIdentifier: snapshot.timeZoneIdentifier, base: calendar)
        let anchorDayKey = snapshot.scheduledDayKey.isEmpty
            ? ScheduleDayKey.format(snapshot.scheduledDate,
                                    timeZoneIdentifier: snapshot.timeZoneIdentifier,
                                    calendar: calendar)
            : snapshot.scheduledDayKey
        let endKey = snapshot.repeatEndDayKey
        let time = working.dateComponents([.hour, .minute, .second],
                                          from: snapshot.scheduledDate)
        var result: [ScheduledWorkoutOccurrence] = []

        func append(_ date: Date, isRepeating: Bool, dayKey: String,
                    override: ScheduleOccurrenceOverride) {
            result.append(ScheduledWorkoutOccurrence(
                recordID: snapshot.id, date: date, title: snapshot.title,
                durationMinutes: snapshot.durationMinutes, isRepeating: isRepeating,
                occurrenceDayKey: dayKey, status: .skipped,
                routineReference: snapshot.routineReference,
                sessionID: override.sessionID))
        }

        for override in snapshot.occurrenceOverrides where override.status == .skipped {
            let originalKey = override.occurrenceDayKey
            guard originalKey >= anchorDayKey else { continue }
            if !endKey.isEmpty && originalKey > endKey { continue }
            if snapshot.repeatWeekdays.isEmpty {
                guard originalKey == anchorDayKey else { continue }
                let date = snapshot.scheduledDate
                if date >= start, date < end {
                    append(date, isRepeating: false, dayKey: originalKey, override: override)
                }
                continue
            }
            guard let originalDay = ScheduleDayKey.date(
                from: originalKey,
                timeZoneIdentifier: snapshot.timeZoneIdentifier,
                calendar: calendar) else { continue }
            let weekday = ScheduleWeekday.isoWeekday(for: originalDay, calendar: working)
            guard snapshot.repeatWeekdays.contains(weekday) else { continue }
            var comps = working.dateComponents([.year, .month, .day], from: originalDay)
            comps.hour = time.hour
            comps.minute = time.minute
            comps.second = time.second
            comps.timeZone = working.timeZone
            guard let date = working.date(from: comps),
                  date >= start, date < end, date >= snapshot.scheduledDate else { continue }
            append(date, isRepeating: true, dayKey: originalKey, override: override)
        }
        return result.sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            return $0.id < $1.id
        }
    }

    public static func skippedOccurrences(records: [ScheduledWorkoutSnapshot],
                                          from start: Date, to end: Date,
                                          calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        records.flatMap {
            skippedOccurrences(of: $0, from: start, to: end, calendar: calendar)
        }
        .sorted {
            if $0.date != $1.date { return $0.date < $1.date }
            if $0.title != $1.title {
                return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
            return $0.id < $1.id
        }
    }

    public static func skippedOccurrences(on date: Date,
                                          records: [ScheduledWorkoutSnapshot],
                                          calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return skippedOccurrences(records: records, from: start, to: end, calendar: calendar)
    }

    public static func skippedMonthOccurrences(records: [ScheduledWorkoutSnapshot],
                                               in month: CalendarMonth,
                                               calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        let interval = month.monthInterval(calendar: calendar)
        return skippedOccurrences(records: records, from: interval.start,
                                  to: interval.end, calendar: calendar)
    }

    public static func occurrences(records: [ScheduledWorkoutSnapshot],
                                   from start: Date, to end: Date,
                                   calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        records.flatMap { occurrences(of: $0, from: start, to: end, calendar: calendar) }
            .sorted {
                if $0.date != $1.date { return $0.date < $1.date }
                if $0.title != $1.title {
                    return $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
                }
                return $0.id < $1.id
            }
    }

    public static func monthOccurrences(records: [ScheduledWorkoutSnapshot],
                                        in month: CalendarMonth,
                                        calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        let interval = month.monthInterval(calendar: calendar)
        return occurrences(records: records, from: interval.start,
                           to: interval.end, calendar: calendar)
    }

    public static func occurrences(on date: Date,
                                   records: [ScheduledWorkoutSnapshot],
                                   calendar: Calendar = .current) -> [ScheduledWorkoutOccurrence] {
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return occurrences(records: records, from: start, to: end, calendar: calendar)
    }

    /// Convenience for views that hold the records for a single day.
    public static func dayMap(records: [ScheduledWorkoutSnapshot],
                              in month: CalendarMonth,
                              calendar: Calendar = .current) -> [Date: [ScheduledWorkoutOccurrence]] {
        let items = monthOccurrences(records: records, in: month, calendar: calendar)
        var map: [Date: [ScheduledWorkoutOccurrence]] = [:]
        for item in items {
            let day = calendar.startOfDay(for: item.date)
            map[day, default: []].append(item)
        }
        return map
    }
}
