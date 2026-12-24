import CadenceCore
import CadenceFeatures
import Foundation

/// "Done today" on Today: every strength, cardio and yoga session finished
/// since midnight, newest first. Strength and cardio reuse This Week's rules
/// for what counts as completed.
public enum HomeDoneTodayPresenter {
    public enum Kind: Equatable, Sendable { case strength, cardio, mindfulness }

    public struct Item: Equatable, Identifiable, Sendable {
        public let id: UUID
        public let kind: Kind
        public let title: String
        /// "12 sets · 42m · 7:10 AM"
        public let detail: String
        public let occurredAt: Date
    }

    /// One workout is simply shown. Several stay folded behind their count
    /// until the person opens the list.
    public static func isCollapsible(_ items: [Item]) -> Bool { items.count > 1 }

    public static func visible(_ items: [Item], expanded: Bool) -> [Item] {
        isCollapsible(items) && !expanded ? [] : items
    }

    public static func items(sessions: [WorkoutSession], cardio: [CardioWorkout],
                             mindfulness: [MindfulnessSession], now: Date = Date(),
                             calendar: Calendar = .current,
                             time: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }) -> [Item] {
        let workouts = TodayActivityPresenter
            .entries(sessions: sessions, cardio: cardio, now: now, calendar: calendar)
            .map { entry in
                Item(id: entry.sourceId, kind: entry.kind == .strength ? .strength : .cardio,
                     title: entry.title, detail: join([entry.value, time(entry.occurredAt)]),
                     occurredAt: entry.occurredAt)
            }
        let mindful = mindfulness
            .filter { $0.endedAt != nil && calendar.isDate($0.start, inSameDayAs: now) }
            .map { session in
                Item(id: session.id, kind: .mindfulness, title: title(of: session),
                     detail: join([minutes(session.practiceSeconds), time(session.endedAt ?? session.start)]),
                     occurredAt: session.endedAt ?? session.start)
            }
        return (workouts + mindful).sorted { $0.occurredAt > $1.occurredAt }
    }

    private static func join(_ parts: [String]) -> String {
        parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private static func title(of session: MindfulnessSession) -> String {
        if let title = session.routineTitle, !title.isEmpty { return title }
        #if os(Linux)
        return "Yoga"
        #else
        return String(localized: "Yoga", bundle: FeatureLocalization.bundle)
        #endif
    }

    private static func minutes(_ seconds: Double) -> String {
        let value = max(1, Int((seconds / 60).rounded()))
        #if os(Linux)
        return "\(value) min"
        #else
        return String(localized: "\(value) min", bundle: FeatureLocalization.bundle)
        #endif
    }
}
