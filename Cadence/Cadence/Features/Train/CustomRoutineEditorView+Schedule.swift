import SwiftUI
import SwiftData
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

    /// Pre-field-fix schedules may carry the UUID derived from the plan ID
    /// rather than the CustomRoutine row UUID. Include that identity too so a
    /// renamed routine still matches its existing Calendar schedule.
    var legacyPlanRoutineID: UUID? {
        sourcePlan.flatMap { plan -> UUID? in
            guard plan.id.hasPrefix(CustomRoutineFactory.planIDPrefix) else { return nil }
            let raw = String(plan.id.dropFirst(CustomRoutineFactory.planIDPrefix.count))
            return UUID(uuidString: raw)
        }
    }

    /// Read-only preflight for the routine-edit confirmation.
    func existingScheduledInstanceCount(routineID: UUID) throws -> Int {
        try ScheduledWorkoutStore.scheduledInstanceCount(
            matchingRoutineID: routineID,
            additionalRoutineIDs: legacyPlanRoutineID.map { [$0] } ?? [],
            legacyTitle: sourcePlan?.name,
            in: context)
    }

    /// Save entry point. When the edited routine has scheduled instances the
    /// user chooses whether to update them; otherwise the routine saves alone.
    func startRoutineSaveFlow() {
        guard normalizedPlan() != nil else { return }
        do {
            if let editingID {
                let count = try existingScheduledInstanceCount(routineID: editingID)
                if let request = RoutineSchedulePropagationPolicy.request(
                    forScheduledInstanceCount: count) {
                    pendingSchedulePropagation = RoutineSchedulePropagationPrompt(
                        scheduledInstanceCount: request.scheduledInstanceCount) { choice in
                            completeRoutineSave(updateSchedules:
                                RoutineSchedulePropagationPolicy.shouldUpdateSchedules(
                                    for: choice))
                        }
                    return
                }
            }
        } catch {
            saveError = error.localizedDescription
            return
        }
        completeRoutineSave(updateSchedules: false)
    }

    func completeRoutineSave(updateSchedules: Bool) {
        guard persist(propagatingSchedule: updateSchedules) != nil else { return }
        Haptics.prAchieved()
        dismiss()
    }

    /// One save path for Save and Start. Propagation to existing schedules is
    /// explicit: callers pass true only after the user picks "Update".
    func persist(propagatingSchedule: Bool = false) -> WorkoutPlan? {
        guard let plan = normalizedPlan() else { return nil }
        do {
            if let editingID {
                let rows = try context.fetch(FetchDescriptor<CustomRoutine>(
                    predicate: #Predicate { $0.id == editingID }))
                if let row = rows.first {
                    try CustomRoutineStore.update(row, with: plan, in: context)
                } else {
                    try CustomRoutineStore.create(plan, id: editingID, in: context)
                }
                if propagatingSchedule {
                    try syncExistingSchedule(plan: plan, routineID: editingID)
                }
            } else {
                try CustomRoutineStore.create(plan, id: draftRoutineID, in: context)
            }
            return plan
        } catch {
            saveError = error.localizedDescription
            return nil
        }
    }

    /// Persists the edited routine's title and workout snapshot onto matching
    /// scheduled instances, keeping each schedule's date/repeat/duration and
    /// its per-occurrence overrides.
    func syncExistingSchedule(plan: WorkoutPlan, routineID: UUID) throws {
        let editable = EditablePlan.from(
            plan: plan, ladder: plan.repLadder, unit: settings.unit,
            warmupMinutes: settings.warmupMinutes,
            cooldownMinutes: settings.cooldownMinutes)
        guard let data = try? ScheduledWorkoutStore.encode(
            editable, customRoutineID: routineID) else { return }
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
