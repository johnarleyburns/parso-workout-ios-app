import SwiftUI
import SwiftData
import CadenceCore

/// Observes one saved custom routine and hands its decoded plan to the shared
/// read-only detail page. Editing updates the row, so the query re-renders the
/// page with the new plan without a second navigation step.
struct CustomRoutineDetailView: View {
    let routineID: UUID
    let onStart: (WorkoutPlan, [Int]?) -> Void
    let onOpenExercise: ((String) -> Void)?
    let onEdit: ((WorkoutPlan) -> Void)?
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?

    @Query private var routines: [CustomRoutine]

    init(routineID: UUID,
         onStart: @escaping (WorkoutPlan, [Int]?) -> Void,
         onOpenExercise: ((String) -> Void)? = nil,
         onEdit: ((WorkoutPlan) -> Void)? = nil,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil) {
        self.routineID = routineID
        self.onStart = onStart
        self.onOpenExercise = onOpenExercise
        self.onEdit = onEdit
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
        _routines = Query(filter: #Predicate<CustomRoutine> { $0.id == routineID })
    }

    var body: some View {
        if let routine = routines.first,
           routine.deletedAt == nil,
           let plan = try? CustomRoutineStore.plan(for: routine) {
            RoutineDetailView(
                plan: plan,
                onStart: onStart,
                onOpenExercise: onOpenExercise,
                onEdit: editHandler(for: plan),
                scheduleOnly: scheduleOnly,
                initialScheduleDate: initialScheduleDate,
                onScheduled: onScheduled)
        } else {
            ContentUnavailableView(
                "Routine unavailable",
                systemImage: "exclamationmark.triangle",
                description: Text("This routine is no longer available. Return and try again."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        }
    }

    private func editHandler(for plan: WorkoutPlan) -> (() -> Void)? {
        guard let onEdit else { return nil }
        return { onEdit(plan) }
    }
}
