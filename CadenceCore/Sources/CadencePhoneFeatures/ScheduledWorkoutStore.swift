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

    public init(title: String, warmupMinutes: Int, cooldownMinutes: Int,
                exercises: [Exercise], partnerIDs: [UUID], source: Source,
                suggestedWorkoutStyleRaw: String? = nil,
                cardioTypeRaw: String? = nil,
                yogaRoutineID: String? = nil,
                yogaRoutinePayload: CustomYogaRoutinePayload? = nil) {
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
    }

    public init(plan: EditablePlan) {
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
            suggestedWorkoutStyleRaw: plan.suggestedWorkoutStyle?.rawValue)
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

    public init(title: String, payloadData: Data,
                payloadVersion: Int = ScheduledWorkoutPayload.currentVersion,
                scheduledDate: Date, durationMinutes: Int = 30,
                repeatWeekdays: Set<Int> = [],
                timeZoneIdentifier: String = "") {
        self.title = title
        self.payloadData = payloadData
        self.payloadVersion = payloadVersion
        self.scheduledDate = scheduledDate
        self.durationMinutes = max(1, durationMinutes)
        self.repeatWeekdays = repeatWeekdays.filter { (1...7).contains($0) }
        self.timeZoneIdentifier = timeZoneIdentifier
    }
}

public enum ScheduledWorkoutStore {
    public static let currentPayloadVersion = ScheduledWorkoutPayload.currentVersion

    public static func encode(_ plan: EditablePlan) throws -> Data {
        try JSONEncoder().encode(ScheduledWorkoutPayload(plan: plan))
    }

    public static func encode(cardioType: CardioType, title: String? = nil) throws -> Data {
        try JSONEncoder().encode(ScheduledWorkoutPayload(cardioType: cardioType, title: title))
    }

    public static func encode(yogaPlan: YogaRoutinePlan) throws -> Data {
        try JSONEncoder().encode(ScheduledWorkoutPayload(yogaPlan: yogaPlan))
    }

    public static func decode(_ data: Data, version: Int) throws -> EditablePlan {
        guard version == currentPayloadVersion else {
            throw ScheduledWorkoutStoreError.unsupportedPayloadVersion(version)
        }
        let payload = try JSONDecoder().decode(ScheduledWorkoutPayload.self, from: data)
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
            repeatWeekdaysRaw: ScheduleWeekday.encode(draft.repeatWeekdays))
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
            .filter { $0.status != .cancelled && $0.status != .completed }
    }

    @discardableResult
    public static func markStarted(recordID: UUID, sessionID: UUID,
                                   in context: ModelContext) throws -> Bool {
        guard let record = try record(recordID, in: context), record.isVisible else { return false }
        record.status = .started
        record.startedSessionID = sessionID
        record.updatedAt = Date()
        try context.save()
        return true
    }

    @discardableResult
    public static func markCompleted(recordID: UUID, in context: ModelContext) throws -> Bool {
        guard let record = try record(recordID, in: context), record.isVisible else { return false }
        record.status = .completed
        record.updatedAt = Date()
        try context.save()
        return true
    }

    /// Returns a started schedule to the actionable queue when its linked
    /// session was abandoned before completion. Completed/cancelled items are
    /// never resurrected.
    @discardableResult
    public static func markAbandoned(recordID: UUID, in context: ModelContext) throws -> Bool {
        guard let record = try record(recordID, in: context),
              record.status == .started, record.deletedAt == nil else { return false }
        record.status = .scheduled
        record.startedSessionID = nil
        record.updatedAt = Date()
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
        }
    }
}
