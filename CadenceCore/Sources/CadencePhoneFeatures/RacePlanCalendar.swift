import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import Foundation
#if canImport(SwiftData)
import SwiftData

/// Puts a reviewed race plan in the Calendar, keeps it in step with what was
/// done on any watch, and takes it out again.
public enum RacePlanCalendar {
    /// Adds every session at `minutes` after midnight. Returns the plan with the
    /// entries it made; if one fails, none are left behind.
    public static func add(_ plan: RacePlan, startingAt minutes: Int, unit: DistanceUnitPreference,
                           in context: ModelContext, calendar: Calendar = .current) throws -> RacePlan {
        var plan = plan
        var made: [UUID] = []
        do {
            for week in plan.weeks.indices {
                for index in plan.weeks[week].sessions.indices {
                    let session = plan.weeks[week].sessions[index]
                    let title = RacePlanPresentation.calendarTitle(session, goal: plan.goal, unit: unit)
                    let date = calendar.date(byAdding: .minute, value: minutes, to: session.date) ?? session.date
                    let draft = ScheduledWorkoutDraft(
                        title: title,
                        payloadData: try ScheduledWorkoutStore.encode(cardioType: session.type, title: title),
                        scheduledDate: date, durationMinutes: session.minutes)
                    let row = try ScheduledWorkoutStore.create(draft, in: context, calendar: calendar)
                    made.append(row.id)
                    plan.weeks[week].sessions[index].scheduledID = row.id
                }
            }
        } catch {
            for id in made { _ = try? ScheduledWorkoutStore.cancel(recordID: id, in: context) }
            throw error
        }
        return plan
    }

    /// Takes out what is still ahead. Finished sessions stay in the Calendar.
    @discardableResult
    public static func removeUpcoming(_ plan: RacePlan, in context: ModelContext, now: Date = Date(),
                                      calendar: Calendar = .current) throws -> Int {
        let today = calendar.startOfDay(for: now)
        let open = Set(try ScheduledWorkoutStore.active(in: context).filter { $0.status == .scheduled }.map(\.id))
        var removed = 0
        for session in plan.sessions where session.date >= today {
            guard let id = session.scheduledID, open.contains(id) else { continue }
            if try ScheduledWorkoutStore.cancel(recordID: id, in: context) { removed += 1 }
        }
        return removed
    }

    /// Marks sessions done in the Calendar when the workout came from another
    /// watch or app. Returns how many changed.
    @discardableResult
    public static func markDone(_ plan: RacePlan, entries: [DistanceEntry], in context: ModelContext,
                                now: Date = Date(), calendar: Calendar = .current) throws -> Int {
        let states = RacePlanProgress.states(plan, entries: entries, now: now, calendar: calendar)
        let open = Set(try ScheduledWorkoutStore.active(in: context).filter { $0.status == .scheduled }.map(\.id))
        var changed = 0
        for session in plan.sessions where states[session.id] == .done {
            guard let id = session.scheduledID, open.contains(id) else { continue }
            if try ScheduledWorkoutStore.markCompleted(recordID: id, in: context, now: now, calendar: calendar) { changed += 1 }
        }
        return changed
    }
}
#endif
