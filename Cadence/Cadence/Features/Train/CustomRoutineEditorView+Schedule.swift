import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

// CustomRoutineEditorView+Schedule keeps the schedule payload tied to the
// editor's stable draftRoutineID so row, plan, and Calendar schedule identity
// never diverge.

extension CustomRoutineEditorView {
    var editableSchedulePlan: EditablePlan? {
        guard let plan = normalizedPlan() else { return nil }
        return EditablePlan.from(plan: plan, ladder: plan.repLadder,
                                 unit: settings.unit,
                                 warmupMinutes: settings.warmupMinutes,
                                 cooldownMinutes: settings.cooldownMinutes)
    }

    var scheduleEstimateMinutes: Int? {
        editableSchedulePlan.flatMap {
            WorkoutDurationEstimator.estimate(plan: $0, workSecondsSamples: [])?.minutes
        }
    }

    var schedulePayloadData: Data? {
        guard let editableSchedulePlan else { return nil }
        return try? ScheduledWorkoutStore.encode(editableSchedulePlan,
                                                 customRoutineID: draftRoutineID)
    }

    var scheduleDefaultMinutes: Int {
        ScheduledWorkoutDefaults.minutes(estimate: scheduleEstimateMinutes)
    }

    @ViewBuilder
    var routineScheduleSection: some View {
        Section {
            let title = trimmedName.isEmpty ? String(localized: "Workout") : trimmedName
            ScheduleWorkoutSection(
                title: title,
                payloadData: schedulePayloadData ?? Data(),
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                defaultDurationMinutes: schedulePayloadData == nil
                    ? ScheduledWorkoutDefaults.fallbackMinutes : scheduleDefaultMinutes,
                hasDurationEstimate: schedulePayloadData != nil && scheduleEstimateMinutes != nil,
                initialDate: scheduleOnly ? initialScheduleDate : nil,
                forcedOn: scheduleOnly,
                isSaveDisabled: !canSave,
                beforeSave: { persist() != nil },
                onSaved: scheduleOnly ? { onScheduled?() } : nil)
        }
    }

    /// Editing an existing custom routine persists any schedule made from it
    /// at Save time, keeping the schedule's date/repeat/duration and updating
    /// the title and workout snapshot in place.
    func syncExistingSchedule(plan: WorkoutPlan, routineID: UUID) throws {
        let editable = EditablePlan.from(
            plan: plan, ladder: plan.repLadder, unit: settings.unit,
            warmupMinutes: settings.warmupMinutes,
            cooldownMinutes: settings.cooldownMinutes)
        guard let data = try? ScheduledWorkoutStore.encode(
            editable, customRoutineID: routineID) else { return }
        // Pre-field-fix schedules may carry the UUID derived from the plan ID
        // rather than the CustomRoutine row UUID. Include that identity too so
        // a renamed routine still updates its existing Calendar schedule.
        let legacyPlanRoutineID = sourcePlan.flatMap { plan -> UUID? in
            guard plan.id.hasPrefix(CustomRoutineFactory.planIDPrefix) else { return nil }
            let raw = String(plan.id.dropFirst(CustomRoutineFactory.planIDPrefix.count))
            return UUID(uuidString: raw)
        }
        let updated = try ScheduledWorkoutStore.updateSchedules(
            matchingRoutineID: routineID,
            additionalRoutineIDs: legacyPlanRoutineID.map { [$0] } ?? [],
            legacyTitle: sourcePlan?.name,
            title: plan.name,
            payloadData: data,
            payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
            in: context)
        for id in updated {
            NotificationCenter.default.post(name: .scheduledWorkoutChanged, object: id)
        }
    }
}
