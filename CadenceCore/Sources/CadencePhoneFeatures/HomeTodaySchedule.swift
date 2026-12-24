import CadenceCore
import Foundation

/// One visible scheduled-workout occurrence for today. The occurrence ID is
/// derived from the saved record and occurrence date so a repeating schedule
/// has a stable identity for the day without mutating the stored row.
public struct HomeTodayScheduledItem: Identifiable, Equatable, Sendable {
    public let recordID: UUID
    public let occurrenceID: String
    public let title: String
    public let scheduledDate: Date
    public let durationMinutes: Int
    public let isRepeating: Bool
    public let modality: HomeWorkoutModality?
    /// Original local day key of this occurrence; survives rescheduling.
    public let occurrenceDayKey: String
    public let status: ScheduleOccurrenceStatus

    public var id: String { occurrenceID }

    public init(recordID: UUID, occurrenceID: String, title: String,
                scheduledDate: Date, durationMinutes: Int, isRepeating: Bool,
                modality: HomeWorkoutModality? = nil,
                occurrenceDayKey: String = "",
                status: ScheduleOccurrenceStatus = .scheduled) {
        self.recordID = recordID
        self.occurrenceID = occurrenceID
        self.title = title
        self.scheduledDate = scheduledDate
        self.durationMinutes = max(1, durationMinutes)
        self.isRepeating = isRepeating
        self.modality = modality
        self.occurrenceDayKey = occurrenceDayKey
        self.status = status
    }
}

/// Grounded scheduled-workout copy for Home's suggestion context. The time is
/// already formatted so the model only sees a user-visible time string.
public struct HomeScheduledCoachItem: Equatable, Sendable {
    public let title: String
    public let timeText: String
    public let durationMinutes: Int

    public init(title: String, timeText: String, durationMinutes: Int) {
        self.title = title
        self.timeText = timeText
        self.durationMinutes = max(1, durationMinutes)
    }
}

/// Value-only scheduled context passed into the recommendation engine.
public struct HomeScheduledActivity: Equatable, Hashable, Sendable {
    public let title: String
    public let modality: HomeWorkoutModality
    public let scheduledDate: Date

    public init(title: String, modality: HomeWorkoutModality, scheduledDate: Date) {
        self.title = title
        self.modality = modality
        self.scheduledDate = scheduledDate
    }
}

public enum HomeTodaySchedulePresenter {
    /// Exercises of a scheduled strength workout, in order. Empty for cardio,
    /// yoga and anything unreadable.
    public static func exerciseNames(payload: Data, version: Int) -> [String] {
        guard !ScheduledWorkoutStore.isYogaPayload(payload, version: version),
              (try? ScheduledWorkoutStore.decodeCardioType(payload, version: version)) == nil,
              let plan = try? ScheduledWorkoutStore.decode(payload, version: version) else { return [] }
        return plan.exercises.map(\.name)
    }

    /// Expands today's saved schedules (one-off and repeating) and keeps the
    /// presenter's deterministic chronological order.
    public static func items(records: [ScheduledWorkoutSnapshot],
                             modalities: [UUID: HomeWorkoutModality] = [:],
                             now: Date = Date(),
                             calendar: Calendar = .current) -> [HomeTodayScheduledItem] {
        makeItems(ScheduledWorkoutOccurrencePresenter.occurrences(
            on: now, records: records, calendar: calendar), modalities: modalities)
    }

    /// Today's skipped occurrences remain off the main card but are exposed so
    /// the user can restore one.
    public static func skippedItems(records: [ScheduledWorkoutSnapshot],
                                    modalities: [UUID: HomeWorkoutModality] = [:],
                                    now: Date = Date(),
                                    calendar: Calendar = .current) -> [HomeTodayScheduledItem] {
        makeItems(ScheduledWorkoutOccurrencePresenter.skippedOccurrences(
            on: now, records: records, calendar: calendar), modalities: modalities)
    }

    private static func makeItems(_ occurrences: [ScheduledWorkoutOccurrence],
                                  modalities: [UUID: HomeWorkoutModality]) -> [HomeTodayScheduledItem] {
        occurrences.map { occurrence in
            HomeTodayScheduledItem(
                recordID: occurrence.recordID,
                occurrenceID: occurrence.id,
                title: occurrence.title,
                scheduledDate: occurrence.date,
                durationMinutes: occurrence.durationMinutes,
                isRepeating: occurrence.isRepeating,
                modality: modalities[occurrence.recordID],
                occurrenceDayKey: occurrence.occurrenceDayKey,
                status: occurrence.status)
        }
    }

    /// The first upcoming scheduled item today, or the first item when the
    /// scheduled time has already passed.
    public static func featured(_ items: [HomeTodayScheduledItem],
                                now: Date = Date()) -> HomeTodayScheduledItem? {
        items.first { $0.scheduledDate >= now } ?? items.first
    }

    public static func timeText(for date: Date,
                                calendar: Calendar = .current,
                                locale: Locale = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    public static func coachItems(_ items: [HomeTodayScheduledItem],
                                  calendar: Calendar = .current,
                                  locale: Locale = .current) -> [HomeScheduledCoachItem] {
        items.map { item in
            HomeScheduledCoachItem(
                title: item.title,
                timeText: timeText(for: item.scheduledDate,
                                   calendar: calendar, locale: locale),
                durationMinutes: item.durationMinutes)
        }
    }

    public static func recommendationContexts(_ items: [HomeTodayScheduledItem]) -> [HomeScheduledActivity] {
        items.compactMap { item in
            guard let modality = item.modality else { return nil }
            return HomeScheduledActivity(title: item.title,
                                         modality: modality,
                                         scheduledDate: item.scheduledDate)
        }
    }
}
