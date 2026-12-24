import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    func materializePlan(_ plan: EditablePlan) throws -> WorkoutSession {
        let session = try WorkoutRepository.startSession(
            from: plan.unifiedSession(),
            athlete: AthleteExecutionSnapshot(),
            exerciseNameByKey: Dictionary(plan.exercises.map {
                (ExerciseLibrary.template(matching: $0.name)?.sourceExerciseID
                    ?? ExerciseLibrary.lookupKey($0.name), $0.name)
            }, uniquingKeysWith: { first, _ in first }),
            in: context)
        session.enginePlanId = plan.enginePlanId
        session.engineRevisionId = plan.engineRevisionId
        session.enginePlanJSON = plan.enginePlanJSON
        session.activePartnerIDs = plan.partnerIDs.map(\.uuidString)
        session.plannedPerformerPrescriptions = plan.performerPrescriptions()
        // Planned length only; `cooldownSeconds` records a cool-down actually done.
        PlannedCooldownStore().save(minutes: plan.cooldownMinutes, sessionID: session.id)
        if let target = scheduledWorkoutBeingStarted {
            let recordID = target.recordID
            if let scheduled = try? context.fetch(FetchDescriptor<ScheduledWorkout>(
                predicate: #Predicate { $0.id == recordID })).first {
                session.scheduledWorkoutID = recordID
                session.scheduledOccurrenceDayKey = target.occurrenceDayKey.isEmpty
                    ? nil : target.occurrenceDayKey
                _ = try? ScheduledWorkoutStore.markStarted(
                    recordID: scheduled.id,
                    sessionID: session.id,
                    in: context,
                    occurrenceDate: session.date,
                    occurrenceDayKey: target.occurrenceDayKey.isEmpty
                        ? nil : target.occurrenceDayKey)
            }
            scheduledWorkoutBeingStarted = nil
        }
        try context.save()
        return session
    }
}
