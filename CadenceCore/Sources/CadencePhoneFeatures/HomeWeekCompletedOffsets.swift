#if canImport(SwiftData)
import CadenceCore
import Foundation

/// Pure week-completion offsets so Home never scans all history in its body.
public enum HomeWeekCompletedOffsets {
    public static func make(sessions: [WorkoutSession],
                     cardio: [CardioWorkout],
                     mindfulness: [MindfulnessSession],
                     weekStart: Date) -> Set<Int> {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = Calendar.current.timeZone
        var days = Set<Date>()
        for session in sessions where session.deletedAt == nil && session.countsAsStrengthHistory {
            days.insert(calendar.startOfDay(for: session.date))
        }
        for workout in cardio where workout.deletedAt == nil && workout.end != nil {
            days.insert(calendar.startOfDay(for: workout.start))
        }
        for session in mindfulness where session.kind == .yoga && session.endedAt != nil {
            days.insert(calendar.startOfDay(for: session.start))
        }
        var offsets = Set<Int>()
        for day in days {
            let offset = calendar.dateComponents([.day], from: weekStart, to: day).day ?? -1
            if offset >= 0 && offset < 7 { offsets.insert(offset) }
        }
        return offsets
    }
}
#endif
