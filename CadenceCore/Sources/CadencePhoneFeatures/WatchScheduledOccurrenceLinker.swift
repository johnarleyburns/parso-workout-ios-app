#if canImport(SwiftData)
import Foundation
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Links Watch-side workout events (strength log/end/discard, cardio
/// completion) back to the scheduled occurrence they started. Every operation
/// is idempotent and soft: rows, history and the frozen payload stay intact.
public enum WatchScheduledOccurrenceLinker {
    @discardableResult
    public static func startStrength(recordID: UUID,
                                     sessionID: UUID,
                                     occurrenceDayKey: String?,
                                     date: Date,
                                     in context: ModelContext,
                                     now: Date = Date(),
                                     calendar: Calendar = .current) throws -> Bool {
        guard let record = try fetch(recordID, in: context) else { return false }
        let key = validDayKey(occurrenceDayKey)
        if let key {
            if let existing = record.occurrenceOverrides.first(where: {
                $0.occurrenceDayKey == key
            }) {
                if existing.status == .completed { return false }
                if existing.status == .started, existing.sessionID == sessionID { return false }
            }
        } else if !record.isRepeating {
            if record.status == .completed { return false }
            if record.status == .started, record.startedSessionID == sessionID { return false }
        }
        return try ScheduledWorkoutStore.markStarted(
            recordID: recordID,
            sessionID: sessionID,
            in: context,
            occurrenceDate: date,
            occurrenceDayKey: key,
            now: now,
            calendar: calendar)
    }

    @discardableResult
    public static func completeStrength(recordID: UUID,
                                        sessionID: UUID,
                                        occurrenceDayKey: String?,
                                        date: Date,
                                        in context: ModelContext,
                                        now: Date = Date(),
                                        calendar: Calendar = .current) throws -> Bool {
        guard let record = try fetch(recordID, in: context) else { return false }
        let key = validDayKey(occurrenceDayKey)
        if let key, let existing = record.occurrenceOverrides.first(where: {
            $0.occurrenceDayKey == key
        }), existing.status == .completed { return false }
        if !record.isRepeating, record.status == .completed { return false }
        return try ScheduledWorkoutStore.markCompleted(
            recordID: recordID,
            in: context,
            sessionID: sessionID,
            occurrenceDate: date,
            occurrenceDayKey: key,
            now: now,
            calendar: calendar)
    }

    @discardableResult
    public static func abandonStrength(recordID: UUID,
                                       sessionID: UUID,
                                       occurrenceDayKey: String?,
                                       date: Date,
                                       in context: ModelContext,
                                       now: Date = Date(),
                                       calendar: Calendar = .current) throws -> Bool {
        guard try fetch(recordID, in: context) != nil else { return false }
        return try ScheduledWorkoutStore.markAbandoned(
            recordID: recordID,
            in: context,
            sessionID: sessionID,
            occurrenceDate: date,
            occurrenceDayKey: validDayKey(occurrenceDayKey),
            now: now,
            calendar: calendar)
    }

    @discardableResult
    public static func completeCardio(_ completion: WatchCardioCompletion,
                                      in context: ModelContext,
                                      now: Date = Date(),
                                      calendar: Calendar = .current) throws -> Bool {
        guard let recordID = completion.scheduledWorkoutID,
              let record = try fetch(recordID, in: context) else { return false }
        let key = validDayKey(completion.scheduledOccurrenceDayKey)
        if let key, let existing = record.occurrenceOverrides.first(where: {
            $0.occurrenceDayKey == key
        }), existing.status == .completed { return false }
        if !record.isRepeating, record.status == .completed { return false }
        return try ScheduledWorkoutStore.markCompleted(
            recordID: recordID,
            in: context,
            sessionID: nil,
            occurrenceDate: completion.start,
            occurrenceDayKey: key,
            now: now,
            calendar: calendar)
    }

    private static func fetch(_ id: UUID, in context: ModelContext) throws -> ScheduledWorkout? {
        try context.fetch(FetchDescriptor<ScheduledWorkout>(
            predicate: #Predicate { $0.id == id }
        )).first
    }

    private static func validDayKey(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              ScheduleDayKey.isValid(trimmed) else { return nil }
        return trimmed
    }
}
#endif
