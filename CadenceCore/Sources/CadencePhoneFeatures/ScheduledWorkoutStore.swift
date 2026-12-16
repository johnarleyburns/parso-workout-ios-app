import CadenceFeatures
import Foundation
#if canImport(SwiftData)
import SwiftData
#endif
import CadenceCore
import CadenceWorkoutFeatures

/// Codable value snapshot used by the one-off schedule feature. The snapshot is
/// intentionally independent of the mutable editor and of any future coach
/// regeneration.
public struct ScheduledWorkoutPayload: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public enum Source: String, Codable, Sendable {
        case custom
        case personalized
        case previousWorkout
        case routine
    }

    public struct Performer: Codable, Equatable, Sendable {
        public var performerID: UUID?
        public var name: String
        public var sets: [Set]

        public init(performerID: UUID?, name: String, sets: [Set]) {
            self.performerID = performerID
            self.name = name
            self.sets = sets
        }
    }

    public struct Set: Codable, Equatable, Sendable {
        public var targetReps: Int
        public var targetWeight: Double?
        public var loadMode: String
        public var oneRepMaxPercent: Double?

        public init(targetReps: Int, targetWeight: Double?, loadMode: String,
                    oneRepMaxPercent: Double?) {
            self.targetReps = targetReps
            self.targetWeight = targetWeight
            self.loadMode = loadMode
            self.oneRepMaxPercent = oneRepMaxPercent
        }
    }

    public struct Exercise: Codable, Equatable, Sendable {
        public var id: UUID
        public var name: String
        public var notes: String
        public var sets: [Set]
        public var performerPlans: [Performer]

        public init(id: UUID, name: String, notes: String, sets: [Set],
                    performerPlans: [Performer]) {
            self.id = id
            self.name = name
            self.notes = notes
            self.sets = sets
            self.performerPlans = performerPlans
        }
    }

    public var title: String
    public var warmupMinutes: Int
    public var cooldownMinutes: Int
    public var exercises: [Exercise]
    public var partnerIDs: [UUID]
    public var source: Source
    /// Retains the exact suggestion boundary so a scheduled Personalized
    /// workout keeps its selected style when it is started or rescheduled.
    /// Optional for payloads written before this field existed.
    public var suggestedWorkoutStyleRaw: String?
    /// Set for a scheduled cardio start. Strength schedules continue to use
    /// `exercises`; keeping this additive preserves existing payloads.
    public var cardioTypeRaw: String?
    /// Optional yoga snapshot. Pose IDs and holds are stored so scheduled yoga
    /// routines survive catalog/localization updates and old payloads still
    /// decode because both fields are optional.
    public var yogaRoutineID: String?
    public var yogaRoutinePayload: CustomYogaRoutinePayload?
    /// Additive provenance for custom strength routine schedules so an edit to
    /// the routine can update its existing schedule at save time. Optional so
    /// existing strength/cardio/yoga payloads decode unchanged.
    public var customRoutineID: UUID?

    public init(title: String, warmupMinutes: Int, cooldownMinutes: Int,
                exercises: [Exercise], partnerIDs: [UUID], source: Source,
                suggestedWorkoutStyleRaw: String? = nil,
                cardioTypeRaw: String? = nil,
                yogaRoutineID: String? = nil,
                yogaRoutinePayload: CustomYogaRoutinePayload? = nil,
                customRoutineID: UUID? = nil) {
        self.title = title
        self.warmupMinutes = warmupMinutes
        self.cooldownMinutes = cooldownMinutes
        self.exercises = exercises
        self.partnerIDs = partnerIDs
        self.source = source
        self.suggestedWorkoutStyleRaw = suggestedWorkoutStyleRaw
        self.cardioTypeRaw = cardioTypeRaw
        self.yogaRoutineID = yogaRoutineID
        self.yogaRoutinePayload = yogaRoutinePayload
        self.customRoutineID = customRoutineID
    }

    public init(plan: EditablePlan, customRoutineID: UUID? = nil) {
        let source: Source
        if plan.suggestedWorkoutStyle != nil {
            source = .personalized
        } else if plan.title.localizedCaseInsensitiveContains("previous") {
            source = .previousWorkout
        } else {
            source = .custom
        }
        self.init(
            title: plan.title,
            warmupMinutes: plan.warmupMinutes,
            cooldownMinutes: plan.cooldownMinutes,
            exercises: plan.exercises.map { exercise in
                Exercise(
                    id: exercise.id,
                    name: exercise.name,
                    notes: exercise.notes,
                    sets: exercise.sets.map { set in
                        Set(targetReps: set.targetReps,
                            targetWeight: set.targetWeight,
                            loadMode: set.loadMode.rawValue,
                            oneRepMaxPercent: set.oneRepMaxPercent)
                    },
                    performerPlans: exercise.performerPlans.map { performer in
                        Performer(
                            performerID: performer.performerID,
                            name: performer.name,
                            sets: performer.sets.map { set in
                                Set(targetReps: set.targetReps,
                                    targetWeight: set.targetWeight,
                                    loadMode: set.loadMode.rawValue,
                                    oneRepMaxPercent: set.oneRepMaxPercent)
                            })
                    })
            },
            partnerIDs: plan.partnerIDs,
            source: source,
            suggestedWorkoutStyleRaw: plan.suggestedWorkoutStyle?.rawValue,
            customRoutineID: customRoutineID)
    }

    public init(cardioType: CardioType, title: String? = nil) {
        self.init(title: title ?? cardioType.displayName,
                  warmupMinutes: 0,
                  cooldownMinutes: 0,
                  exercises: [],
                  partnerIDs: [],
                  source: .custom,
                  cardioTypeRaw: cardioType.rawValue)
    }

    public init(yogaPlan: YogaRoutinePlan) {
        self.init(title: yogaPlan.title,
                  warmupMinutes: 0,
                  cooldownMinutes: 0,
                  exercises: [],
                  partnerIDs: [],
                  source: .routine,
                  yogaRoutineID: yogaPlan.id,
                  yogaRoutinePayload: CustomYogaRoutineFactory.copy(yogaPlan))
    }

    public var isYoga: Bool { yogaRoutinePayload != nil }

    /// Modality of the saved snapshot, used by Home's schedule-aware
    /// recommendation and Coach says context.
    public var modality: HomeWorkoutModality {
        if isYoga { return .yoga }
        if cardioType() != nil { return .cardio }
        return .strength
    }

    /// Routine identity carried by a strength or yoga schedule payload.
    public var routineID: UUID? {
        if let customRoutineID { return customRoutineID }
        guard let yogaRoutineID else { return nil }
        if let direct = UUID(uuidString: yogaRoutineID) { return direct }
        let prefix = CustomYogaRoutineFactory.planIDPrefix
        guard yogaRoutineID.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(yogaRoutineID.dropFirst(prefix.count)))
    }

    public func editablePlan() -> EditablePlan {
        EditablePlan(
            title: title,
            warmupMinutes: warmupMinutes,
            cooldownMinutes: cooldownMinutes,
            exercises: exercises.map { exercise in
                EditableExercise(
                    name: exercise.name,
                    sets: exercise.sets.map(Self.editableSet),
                    notes: exercise.notes,
                    performerPlans: exercise.performerPlans.map { performer in
                        EditablePerformerPlan(
                            performerID: performer.performerID,
                            name: performer.name,
                            sets: performer.sets.map(Self.editableSet))
                    })
            },
            partnerIDs: partnerIDs,
            suggestedWorkoutStyle: suggestedWorkoutStyleRaw
                .flatMap(SuggestedWorkoutStyle.init(rawValue:))
                ?? (source == .personalized ? .fitness : nil))
    }

    public func cardioType() -> CardioType? {
        guard let cardioTypeRaw else { return nil }
        return CardioType(rawValue: cardioTypeRaw)
    }

    private static func editableSet(_ set: Set) -> EditableSet {
        EditableSet(
            targetReps: set.targetReps,
            targetWeight: set.targetWeight,
            loadMode: EditableLoadMode(rawValue: set.loadMode) ?? .straight,
            oneRepMaxPercent: set.oneRepMaxPercent)
    }
}

/// Complete value snapshot used by Calendar create/update. Keeping this as a
/// plain value makes the store APIs testable without exposing mutable rows.
public struct ScheduledWorkoutDraft: Equatable, Sendable {
    public var title: String
    public var payloadData: Data
    public var payloadVersion: Int
    public var scheduledDate: Date
    public var durationMinutes: Int
    public var repeatWeekdays: Set<Int>
    public var timeZoneIdentifier: String
    /// Inclusive last local day key for a repeat rule; empty = no end.
    public var repeatEndDayKey: String
    /// Explicit routine/workout identity separate from the frozen snapshot.
    /// When nil, create/update resolve it from the payload.
    public var routineReference: RoutineReference?

    public init(title: String, payloadData: Data,
                payloadVersion: Int = ScheduledWorkoutPayload.currentVersion,
                scheduledDate: Date, durationMinutes: Int = 30,
                repeatWeekdays: Set<Int> = [],
                timeZoneIdentifier: String = "",
                repeatEndDayKey: String = "",
                routineReference: RoutineReference? = nil) {
        self.title = title
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.scheduledDate = scheduledDate
        self.durationMinutes = max(1, durationMinutes)
        self.repeatWeekdays = repeatWeekdays.filter { (1...7).contains($0) }
        self.timeZoneIdentifier = timeZoneIdentifier
        self.repeatEndDayKey = ScheduleDayKey.isValid(repeatEndDayKey)
            ? repeatEndDayKey : ""
        self.routineReference = routineReference
    }
}

public enum ScheduledWorkoutStore {
    public static let currentPayloadVersion = ScheduledWorkoutPayload.currentVersion

    public static func encode(_ plan: EditablePlan,
                              customRoutineID: UUID? = nil) throws -> Data {
        try JSONEncoder().encode(ScheduledWorkoutPayload(plan: plan,
                                                         customRoutineID: customRoutineID))
    }

    public static func encode(cardioType: CardioType, title: String? = nil) throws -> Data {
        try JSONEncoder().encode(ScheduledWorkoutPayload(cardioType: cardioType, title: title))
    }

    public static func encode(yogaPlan: YogaRoutinePlan) throws -> Data {
        try JSONEncoder().encode(ScheduledWorkoutPayload(yogaPlan: yogaPlan))
    }

    /// Re-encodes an edited yoga snapshot without requiring the catalog, so
    /// Calendar edits preserve every stored pose step (including ones a
    /// catalog update might not currently resolve).
    public static func encode(yogaPayload: CustomYogaRoutinePayload,
                              routineID: String? = nil) throws -> Data {
        let payload = ScheduledWorkoutPayload(
            title: yogaPayload.title,
            warmupMinutes: 0,
            cooldownMinutes: 0,
            exercises: [],
            partnerIDs: [],
            source: .routine,
            yogaRoutineID: routineID,
            yogaRoutinePayload: yogaPayload)
        return try JSONEncoder().encode(payload)
    }

    /// Full additive payload decode used by the Calendar editor to show and
    /// edit the complete scheduled workout (strength, cardio, or yoga).
    public static func decodePayload(_ data: Data, version: Int) throws -> ScheduledWorkoutPayload {
        guard version == currentPayloadVersion else {
            throw ScheduledWorkoutStoreError.unsupportedPayloadVersion(version)
        }
        return try JSONDecoder().decode(ScheduledWorkoutPayload.self, from: data)
    }

    public static func decode(_ data: Data, version: Int) throws -> EditablePlan {
        let payload = try decodePayload(data, version: version)
        guard payload.cardioType() == nil else {
            throw ScheduledWorkoutStoreError.notACardioPayload
        }
        guard !payload.isYoga else {
            throw ScheduledWorkoutStoreError.notAStrengthPayload
        }
        return payload.editablePlan()
    }

    public static func decodeCardioType(_ data: Data, version: Int) throws -> CardioType {
        guard version == currentPayloadVersion else {
            throw ScheduledWorkoutStoreError.unsupportedPayloadVersion(version)
        }
        let payload = try JSONDecoder().decode(ScheduledWorkoutPayload.self, from: data)
        guard !payload.isYoga else {
            throw ScheduledWorkoutStoreError.notACardioPayload
        }
        guard let type = payload.cardioType() else {
            throw ScheduledWorkoutStoreError.notACardioPayload
        }
        return type
    }

    public static func decodeYogaPlan(_ data: Data, version: Int,
                                      catalog: YogaCatalog) throws -> YogaRoutinePlan {
        guard version == currentPayloadVersion else {
            throw ScheduledWorkoutStoreError.unsupportedPayloadVersion(version)
        }
        let payload = try JSONDecoder().decode(ScheduledWorkoutPayload.self, from: data)
        guard let yoga = payload.yogaRoutinePayload else {
            throw ScheduledWorkoutStoreError.notAYogaPayload
        }
        let id = payload.yogaRoutineID.flatMap(UUID.init(uuidString:)) ?? UUID()
        return CustomYogaRoutineFactory.plan(id: id, payload: yoga, catalog: catalog)
    }

    public static func isYogaPayload(_ data: Data, version: Int) -> Bool {
        guard version == currentPayloadVersion,
              let payload = try? JSONDecoder().decode(ScheduledWorkoutPayload.self, from: data) else {
            return false
        }
        return payload.isYoga
    }
}

#if canImport(SwiftData)
extension ScheduledWorkoutStore {
    /// Creates a real scheduled workout row. Existing rows are never touched.
    @discardableResult
    public static func create(_ draft: ScheduledWorkoutDraft,
                              in context: ModelContext,
                              now: Date = Date(),
                              originDevice: String = "",
                              calendar: Calendar = .current) throws -> ScheduledWorkout {
        let timeZone = draft.timeZoneIdentifier.isEmpty
            ? calendar.timeZone.identifier : draft.timeZoneIdentifier
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let reference = draft.routineReference ?? RoutineReferenceResolver.reference(
            payloadData: draft.payloadData, payloadVersion: draft.payloadVersion)
        let row = ScheduledWorkout(
            scheduledDate: draft.scheduledDate,
            scheduledDayKey: dayKey(for: draft.scheduledDate,
                                    timeZoneIdentifier: timeZone,
                                    calendar: calendar),
            timeZoneIdentifier: timeZone,
            title: title.isEmpty
                ? String(localized: "Workout", bundle: FeatureLocalization.bundle) : title,
            payloadData: draft.payloadData,
            payloadVersion: draft.payloadVersion,
            createdAt: now,
            updatedAt: now,
            originDevice: originDevice,
            durationMinutes: max(1, draft.durationMinutes),
            repeatWeekdaysRaw: ScheduleWeekday.encode(draft.repeatWeekdays),
            routineReference: reference,
            repeatEndDayKey: draft.repeatEndDayKey)
        context.insert(row)
        do {
            try context.save()
        } catch {
            context.delete(row)
            throw error
        }
        return row
    }

    /// Updates schedule metadata and snapshot in place, preserving the row ID,
    /// creation date, and any legacy fields. Cancelled/missing rows are left
    /// untouched and return false.
    @discardableResult
    public static func update(recordID: UUID,
                              with draft: ScheduledWorkoutDraft,
                              in context: ModelContext,
                              now: Date = Date(),
                              calendar: Calendar = .current) throws -> Bool {
        guard let row = try record(recordID, in: context),
              row.deletedAt == nil,
              row.status != .cancelled else { return false }
        let timeZone = draft.timeZoneIdentifier.isEmpty
            ? (row.timeZoneIdentifier.isEmpty ? calendar.timeZone.identifier : row.timeZoneIdentifier)
            : draft.timeZoneIdentifier
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        row.scheduledDate = draft.scheduledDate
        row.scheduledDayKey = dayKey(for: draft.scheduledDate,
                                     timeZoneIdentifier: timeZone,
                                     calendar: calendar)
        row.timeZoneIdentifier = timeZone
        row.title = title.isEmpty
            ? String(localized: "Workout", bundle: FeatureLocalization.bundle) : title
        row.payloadData = draft.payloadData
        row.payloadVersion = draft.payloadVersion
        row.durationMinutes = max(1, draft.durationMinutes)
        row.repeatWeekdaysRaw = ScheduleWeekday.encode(draft.repeatWeekdays)
        row.repeatEndDayKey = draft.repeatEndDayKey
        if let reference = draft.routineReference
            ?? RoutineReferenceResolver.reference(payloadData: draft.payloadData,
                                                  payloadVersion: draft.payloadVersion) {
            row.routineReference = reference
        }
        // Individual occurrence edits/status are intentionally preserved.
        row.updatedAt = now
        try context.save()
        return true
    }

    /// Read-only access to legacy saved drafts; creation by date is retired.
    public static func active(in context: ModelContext) throws -> [ScheduledWorkout] {
        try context.fetch(FetchDescriptor<ScheduledWorkout>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\ScheduledWorkout.scheduledDate),
                     SortDescriptor(\ScheduledWorkout.title)]))
            .filter { $0.status != .cancelled && ($0.status != .completed || $0.isRepeating) }
    }

    /// Starts a scheduled occurrence. Repeating schedules write per-occurrence
    /// state for `occurrenceDate` (default now) instead of mutating the series
    /// row, so other days stay untouched. One-off rows keep the legacy row
    /// status transition.
    @discardableResult
    public static func markStarted(recordID: UUID, sessionID: UUID,
                                   in context: ModelContext,
                                   occurrenceDate: Date? = nil,
                                   occurrenceDayKey: String? = nil,
                                   now: Date = Date(),
                                   calendar: Calendar = .current) throws -> Bool {
        guard let record = try record(recordID, in: context), record.isVisible else { return false }
        if record.isRepeating {
            let key = try resolvedOccurrenceDayKey(record: record,
                                                   explicit: occurrenceDayKey,
                                                   matchingSessionID: nil,
                                                   date: occurrenceDate ?? now,
                                                   calendar: calendar)
            return try upsertOccurrence(recordID: record.id,
                                        dayKey: key,
                                        status: .started,
                                        sessionID: sessionID,
                                        clearSession: false,
                                        preserveReschedule: true,
                                        rescheduledDate: nil,
                                        in: context,
                                        now: now)
        }
        record.status = .started
        record.startedSessionID = sessionID
        record.updatedAt = now
        try context.save()
        return true
    }

    /// Completes a scheduled occurrence. For repeating rules this hides only
    /// that day's occurrence and leaves future repeats active. One-off rows
    /// keep the legacy row-level completion behavior.
    @discardableResult
    public static func markCompleted(recordID: UUID, in context: ModelContext,
                                     sessionID: UUID? = nil,
                                     occurrenceDate: Date? = nil,
                                     occurrenceDayKey: String? = nil,
                                     now: Date = Date(),
                                     calendar: Calendar = .current) throws -> Bool {
        guard let record = try record(recordID, in: context), record.isVisible else { return false }
        if record.isRepeating {
            let key = try resolvedOccurrenceDayKey(record: record,
                                                   explicit: occurrenceDayKey,
                                                   matchingSessionID: sessionID,
                                                   date: occurrenceDate ?? now,
                                                   calendar: calendar)
            return try upsertOccurrence(recordID: record.id,
                                        dayKey: key,
                                        status: .completed,
                                        sessionID: nil,
                                        clearSession: false,
                                        preserveReschedule: true,
                                        rescheduledDate: nil,
                                        rescheduledDayKey: nil,
                                        in: context,
                                        now: now)
        }
        record.status = .completed
        record.updatedAt = now
        try context.save()
        return true
    }

    /// Returns a started schedule to the actionable queue when its linked
    /// session was abandoned before completion. Completed/cancelled items are
    /// never resurrected.
    @discardableResult
    public static func markAbandoned(recordID: UUID, in context: ModelContext,
                                     sessionID: UUID? = nil,
                                     occurrenceDate: Date? = nil,
                                     occurrenceDayKey: String? = nil,
                                     now: Date = Date(),
                                     calendar: Calendar = .current) throws -> Bool {
        guard let record = try record(recordID, in: context),
              record.deletedAt == nil else { return false }
        if record.isRepeating {
            let key = try resolvedOccurrenceDayKey(record: record,
                                                   explicit: occurrenceDayKey,
                                                   matchingSessionID: sessionID,
                                                   date: occurrenceDate ?? now,
                                                   calendar: calendar)
            guard let existing = record.occurrenceOverrides.first(where: {
                $0.occurrenceDayKey == key
            }), existing.status == .started else { return false }
            return try upsertOccurrence(recordID: record.id,
                                        dayKey: key,
                                        status: existing.rescheduledDate == nil ? .scheduled : .rescheduled,
                                        sessionID: nil,
                                        clearSession: true,
                                        preserveReschedule: true,
                                        rescheduledDate: nil,
                                        rescheduledDayKey: nil,
                                        in: context,
                                        now: now)
        }
        guard record.status == .started else { return false }
        record.status = .scheduled
        record.startedSessionID = nil
        record.updatedAt = now
        try context.save()
        return true
    }

    // MARK: - Per-occurrence state (routine/schedule separation)

    @discardableResult
    public static func markOccurrenceStarted(recordID: UUID,
                                             occurrenceDayKey: String,
                                             sessionID: UUID,
                                             in context: ModelContext,
                                             now: Date = Date()) throws -> Bool {
        try validate(occurrenceDayKey: occurrenceDayKey, in: context)
        return try upsertOccurrence(recordID: recordID,
                                    dayKey: occurrenceDayKey,
                                    status: .started,
                                    sessionID: sessionID,
                                    clearSession: false,
                                    preserveReschedule: true,
                                    rescheduledDate: nil,
                                    rescheduledDayKey: nil,
                                    in: context,
                                    now: now)
    }

    @discardableResult
    public static func markOccurrenceCompleted(recordID: UUID,
                                               occurrenceDayKey: String,
                                               in context: ModelContext,
                                               now: Date = Date()) throws -> Bool {
        try validate(occurrenceDayKey: occurrenceDayKey, in: context)
        return try upsertOccurrence(recordID: recordID,
                                    dayKey: occurrenceDayKey,
                                    status: .completed,
                                    sessionID: nil,
                                    clearSession: false,
                                    preserveReschedule: true,
                                    rescheduledDate: nil,
                                    rescheduledDayKey: nil,
                                    in: context,
                                    now: now)
    }

    @discardableResult
    public static func skipOccurrence(recordID: UUID,
                                      occurrenceDayKey: String,
                                      in context: ModelContext,
                                      now: Date = Date()) throws -> Bool {
        try validate(occurrenceDayKey: occurrenceDayKey, in: context)
        return try upsertOccurrence(recordID: recordID,
                                    dayKey: occurrenceDayKey,
                                    status: .skipped,
                                    sessionID: nil,
                                    clearSession: true,
                                    rescheduledDate: nil,
                                    rescheduledDayKey: nil,
                                    in: context,
                                    now: now)
    }

    @discardableResult
    public static func rescheduleOccurrence(recordID: UUID,
                                            occurrenceDayKey: String,
                                            to newDate: Date,
                                            in context: ModelContext,
                                            calendar: Calendar = .current,
                                            now: Date = Date()) throws -> Bool {
        try validate(occurrenceDayKey: occurrenceDayKey, in: context)
        guard let record = try record(recordID, in: context), record.deletedAt == nil,
              record.status != .cancelled else { return false }
        let timeZone = record.timeZoneIdentifier.isEmpty
            ? calendar.timeZone.identifier : record.timeZoneIdentifier
        let newDayKey = ScheduleDayKey.format(newDate, timeZoneIdentifier: timeZone,
                                              calendar: calendar)
        return try upsertOccurrence(recordID: record.id,
                                    dayKey: occurrenceDayKey,
                                    status: .rescheduled,
                                    sessionID: nil,
                                    clearSession: false,
                                    rescheduledDate: newDate,
                                    rescheduledDayKey: newDayKey,
                                    in: context,
                                    now: now)
    }

    @discardableResult
    public static func restoreOccurrence(recordID: UUID,
                                         occurrenceDayKey: String,
                                         in context: ModelContext,
                                         now: Date = Date()) throws -> Bool {
        try validate(occurrenceDayKey: occurrenceDayKey, in: context)
        return try upsertOccurrence(recordID: recordID,
                                    dayKey: occurrenceDayKey,
                                    status: .scheduled,
                                    sessionID: nil,
                                    clearSession: true,
                                    rescheduledDate: nil,
                                    rescheduledDayKey: nil,
                                    in: context,
                                    now: now)
    }

    private static func validate(occurrenceDayKey: String,
                                 in context: ModelContext) throws {
        guard ScheduleDayKey.isValid(occurrenceDayKey) else {
            throw ScheduledWorkoutStoreError.invalidOccurrenceDayKey(occurrenceDayKey)
        }
        _ = context
    }

    private static func occurrenceDayKey(for record: ScheduledWorkout, date: Date,
                                         calendar: Calendar) -> String {
        let timeZone = record.timeZoneIdentifier.isEmpty
            ? calendar.timeZone.identifier : record.timeZoneIdentifier
        return ScheduleDayKey.format(date, timeZoneIdentifier: timeZone, calendar: calendar)
    }

    private static func resolvedOccurrenceDayKey(record: ScheduledWorkout,
                                                 explicit: String?,
                                                 matchingSessionID: UUID?,
                                                 date: Date,
                                                 calendar: Calendar) throws -> String {
        if let explicit {
            let trimmed = explicit.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                guard ScheduleDayKey.isValid(trimmed) else {
                    throw ScheduledWorkoutStoreError.invalidOccurrenceDayKey(explicit)
                }
                return trimmed
            }
        }
        if let matchingSessionID,
           let linked = record.occurrenceOverrides.first(where: {
               $0.sessionID == matchingSessionID
           }) {
            return linked.occurrenceDayKey
        }
        return occurrenceDayKey(for: record, date: date, calendar: calendar)
    }

    @discardableResult
    private static func upsertOccurrence(recordID: UUID,
                                         dayKey: String,
                                         status: ScheduleOccurrenceStatus,
                                         sessionID: UUID?,
                                         clearSession: Bool,
                                         preserveReschedule: Bool = false,
                                         rescheduledDate: Date?,
                                         rescheduledDayKey: String? = nil,
                                         in context: ModelContext,
                                         now: Date) throws -> Bool {
        guard let record = try record(recordID, in: context), record.deletedAt == nil,
              record.status != .cancelled else { return false }
        var overrides = record.occurrenceOverrides
        if let index = overrides.firstIndex(where: { $0.occurrenceDayKey == dayKey }) {
            overrides[index].status = status
            if let sessionID { overrides[index].sessionID = sessionID }
            if clearSession { overrides[index].sessionID = nil }
            if !preserveReschedule {
                overrides[index].rescheduledDate = rescheduledDate
                overrides[index].rescheduledDayKey = rescheduledDayKey
            }
            overrides[index].updatedAt = now
        } else {
            overrides.append(ScheduleOccurrenceOverride(
                occurrenceDayKey: dayKey,
                status: status,
                sessionID: clearSession ? nil : sessionID,
                rescheduledDate: rescheduledDate,
                rescheduledDayKey: rescheduledDayKey,
                updatedAt: now))
        }
        record.occurrenceOverrides = overrides
        record.updatedAt = now
        try context.save()
        return true
    }

    @discardableResult
    public static func cancel(recordID: UUID, in context: ModelContext) throws -> Bool {
        guard let record = try record(recordID, in: context), record.deletedAt == nil else { return false }
        record.status = .cancelled
        record.deletedAt = Date()
        record.updatedAt = Date()
        try context.save()
        return true
    }

    /// Number of visible schedules that would be updated if the user chooses
    /// to propagate an edited routine. Read-only: used to decide whether the
    /// routine editor must ask "Update scheduled instances?" before saving.
    public static func scheduledInstanceCount(matchingRoutineID routineID: UUID,
                                              additionalRoutineIDs: [UUID] = [],
                                              legacyTitle: String? = nil,
                                              in context: ModelContext) throws -> Int {
        try matchingScheduleRows(matchingRoutineID: routineID,
                                 additionalRoutineIDs: additionalRoutineIDs,
                                 legacyTitle: legacyTitle,
                                 in: context).count
    }

    /// Keeps any existing schedule made from an edited custom routine in sync
    /// with its new title and workout payload after the user explicitly opts in
    /// to updating scheduled instances. Rows are matched by routine identity,
    /// with a legacy title fallback for schedules created before identity
    /// provenance was stored. Returns updated row IDs; rows are updated in place
    /// and never deleted or soft-cancelled.
    @discardableResult
    public static func updateSchedules(matchingRoutineID routineID: UUID,
                                       additionalRoutineIDs: [UUID] = [],
                                       legacyTitle: String?,
                                       title: String,
                                       payloadData: Data,
                                       payloadVersion: Int,
                                       in context: ModelContext,
                                       now: Date = Date()) throws -> [UUID] {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let rows = try matchingScheduleRows(matchingRoutineID: routineID,
                                            additionalRoutineIDs: additionalRoutineIDs,
                                            legacyTitle: legacyTitle,
                                            in: context)
        var updated: [UUID] = []
        for row in rows {
            row.title = trimmedTitle.isEmpty
                ? String(localized: "Workout", bundle: FeatureLocalization.bundle) : trimmedTitle
            row.payloadData = payloadData
            row.payloadVersion = payloadVersion
            if let reference = RoutineReferenceResolver.reference(
                payloadData: payloadData, payloadVersion: payloadVersion) {
                row.routineReference = reference
            }
            // Per-occurrence overrides are intentionally preserved.
            row.updatedAt = now
            updated.append(row.id)
        }
        if !updated.isEmpty { try context.save() }
        return updated
    }

    private static func matchingScheduleRows(matchingRoutineID routineID: UUID,
                                             additionalRoutineIDs: [UUID],
                                             legacyTitle: String?,
                                             in context: ModelContext) throws -> [ScheduledWorkout] {
        let rows = try context.fetch(FetchDescriptor<ScheduledWorkout>(
            sortBy: [SortDescriptor(\.scheduledDate)]))
        let routineIDs = Set([routineID] + additionalRoutineIDs)
        let legacyName = legacyTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        return rows.filter { row in
            guard row.isVisible else { return false }
            guard let payload = try? decodePayload(row.payloadData,
                                                   version: row.payloadVersion) else { return false }
            let matchesIdentity = payload.routineID.map(routineIDs.contains) == true
            // Early schedules could carry either no routine identity or the
            // plan-derived UUID rather than the CustomRoutine row UUID. Match a
            // legacy row only when both the schedule title and payload title
            // still carry the old routine name, so an unrelated row with a
            // different schedule title is never rewritten.
            let matchesLegacyTitle = payload.routineID == nil
                && legacyName != nil && !legacyName!.isEmpty
                && row.title == legacyName && payload.title == legacyName
                && (!payload.exercises.isEmpty || payload.isYoga)
            return matchesIdentity || matchesLegacyTitle
        }
    }

    private static func record(_ id: UUID, in context: ModelContext) throws -> ScheduledWorkout? {
        try context.fetch(FetchDescriptor<ScheduledWorkout>(
            predicate: #Predicate { $0.id == id })).first
    }

    private static func dayKey(for date: Date, timeZoneIdentifier: String,
                               calendar: Calendar) -> String {
        var working = calendar
        if let zone = TimeZone(identifier: timeZoneIdentifier) {
            working.timeZone = zone
        }
        let parts = working.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d",
                      parts.year ?? 1, parts.month ?? 1, parts.day ?? 1)
    }
}
#endif

public enum ScheduledWorkoutStoreError: Error, Equatable, Sendable {
    case unsupportedPayloadVersion(Int)
    case notACardioPayload
    case notAStrengthPayload
    case notAYogaPayload
    case invalidOccurrenceDayKey(String)
}

extension ScheduledWorkoutStoreError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .unsupportedPayloadVersion(let version):
            return "This workout was saved by an unsupported version (payload \(version))."
        case .notACardioPayload:
            return "This saved draft is not a cardio workout."
        case .notAStrengthPayload:
            return "This saved draft is not a strength workout."
        case .notAYogaPayload:
            return "This saved draft is not a yoga routine."
        case .invalidOccurrenceDayKey(let key):
            return "The occurrence day key \(key) is invalid."
        }
    }
}
