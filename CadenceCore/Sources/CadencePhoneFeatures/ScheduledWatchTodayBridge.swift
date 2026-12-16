import Foundation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Projects today's visible user-scheduled occurrences into the Watch Today
/// plan and merges them additively with the coach's advisory suggestions.
/// A scheduled session wins a same-modality tie; a different-modality coach
/// suggestion remains available as a second row.
public enum ScheduledWatchTodayBridge {
    public static let occurrenceIDPrefix = "scheduled-occurrence-"

    public static func occurrenceSessionID(recordID: UUID,
                                           occurrenceDayKey: String) -> String {
        occurrenceIDPrefix + recordID.uuidString + "-" + occurrenceDayKey
    }

    /// Today's startable scheduled occurrences (not already started on the
    /// phone, skipped, completed, or cancelled). Strength and cardio map to the
    /// Watch's existing Today session shapes; yoga has no Watch Today launcher
    /// yet and is intentionally omitted.
    public static func sessions(records: [ScheduledWorkoutSnapshot],
                                payloads: [UUID: ScheduledWorkoutPayload],
                                now: Date = Date(),
                                calendar: Calendar = .current) -> [WatchSync.TodayPlan.Session] {
        let occurrences = ScheduledWorkoutOccurrencePresenter.occurrences(
            on: now, records: records, calendar: calendar)
        return occurrences.compactMap { occurrence in
            guard occurrence.status == .scheduled || occurrence.status == .rescheduled,
                  let payload = payloads[occurrence.recordID] else { return nil }
            return session(occurrence: occurrence, payload: payload)
        }
    }

    public static func session(occurrence: ScheduledWorkoutOccurrence,
                               payload: ScheduledWorkoutPayload) -> WatchSync.TodayPlan.Session? {
        guard !payload.isYoga else { return nil }
        let trimmedTitle = occurrence.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmedTitle.isEmpty
            ? (payload.title.isEmpty ? "Workout" : payload.title)
            : trimmedTitle
        let id = occurrenceSessionID(recordID: occurrence.recordID,
                                     occurrenceDayKey: occurrence.occurrenceDayKey)
        if let cardio = payload.cardioType() {
            return WatchSync.TodayPlan.Session(
                id: id,
                kind: .cardio,
                label: title,
                cardioType: cardio.rawValue,
                durationMinutes: occurrence.durationMinutes,
                isUserScheduled: true,
                scheduledWorkoutID: occurrence.recordID,
                occurrenceDayKey: occurrence.occurrenceDayKey)
        }
        let plan = payload.editablePlan()
        let exercises = plan.exercises.filter {
            !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let names = exercises.map(\.name)
        let ladder = exercises.first?.sets.map(\.targetReps) ?? []
        let prescriptions = exercises.map { exercise in
            PlannedExercisePrescription(
                exerciseName: exercise.name,
                sets: exercise.sets.map { set in
                    PlannedSetPrescription(
                        targetReps: set.targetReps,
                        targetWeightKg: set.targetWeight,
                        targetLoadMode: set.loadMode == .straight ? nil : set.loadMode.rawValue,
                        oneRepMaxPercent: set.oneRepMaxPercent)
                },
                supersetGroup: exercise.supersetGroup?.raw)
        }
        let watchPayload = WatchPlanPayload(
            title: title,
            strength: .init(exerciseNames: names, repLadder: ladder,
                            prescriptions: prescriptions))
        return WatchSync.TodayPlan.Session(
            id: id,
            kind: .strength,
            label: title,
            exerciseNames: names,
            repLadder: ladder,
            planPayload: watchPayload,
            isUserScheduled: true,
            scheduledWorkoutID: occurrence.recordID,
            occurrenceDayKey: occurrence.occurrenceDayKey)
    }

    /// Layered plan for Home -> Watch sync. `coach.sessions` remains untouched
    /// when no user-scheduled occurrence is visible today.
    public static func mergedPlan(coach: WatchSync.TodayPlan,
                                  scheduled: [WatchSync.TodayPlan.Session],
                                  updatedAt: Date = Date()) -> WatchSync.TodayPlan {
        guard !scheduled.isEmpty else {
            return WatchSync.TodayPlan(sessions: coach.sessions, updatedAt: updatedAt)
        }
        let scheduledKinds = Set(scheduled.map(\.kind))
        let retainedCoach = coach.sessions.filter { session in
            guard session.kind == .strength || session.kind == .cardio else { return false }
            return !scheduledKinds.contains(session.kind)
        }
        return WatchSync.TodayPlan(sessions: scheduled + retainedCoach,
                                   updatedAt: updatedAt)
    }

    public static func todayPlan(coach: WatchSync.TodayPlan,
                                 records: [ScheduledWorkoutSnapshot],
                                 payloads: [UUID: ScheduledWorkoutPayload],
                                 now: Date = Date(),
                                 calendar: Calendar = .current) -> WatchSync.TodayPlan {
        let scheduled = sessions(records: records, payloads: payloads,
                                 now: now, calendar: calendar)
        return mergedPlan(coach: coach, scheduled: scheduled, updatedAt: now)
    }
}
