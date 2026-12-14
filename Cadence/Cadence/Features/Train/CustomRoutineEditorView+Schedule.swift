import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension CustomRoutineEditorView {
    var editableSchedulePlan: EditablePlan? {
        guard let plan = normalizedPlan() else { return nil }
        return EditablePlan.from(plan: plan, ladder: plan.repLadder,
                                 unit: settings.unit,
                                 warmupMinutes: settings.warmupMinutes,
                                 cooldownMinutes: settings.cooldownMinutes)
    }

    var schedulePayloadData: Data? {
        guard let editableSchedulePlan else { return nil }
        return try? ScheduledWorkoutStore.encode(editableSchedulePlan)
    }

    var scheduleDefaultMinutes: Int {
        let estimate = editableSchedulePlan.flatMap {
            WorkoutDurationEstimator.estimate(plan: $0, workSecondsSamples: [])?.minutes
        }
        return ScheduledWorkoutDefaults.minutes(estimate: estimate)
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
                initialDate: scheduleOnly ? initialScheduleDate : nil,
                forcedOn: scheduleOnly,
                isSaveDisabled: !canSave,
                beforeSave: { persist() != nil },
                onSaved: scheduleOnly ? { onScheduled?() } : nil)
        }
    }
}
