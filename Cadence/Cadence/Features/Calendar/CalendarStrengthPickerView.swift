import SwiftUI
import SwiftData
import CadenceCore
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Existing strength routines plus Create My Own Routine, reused inside the
/// Calendar schedule flow. In the single-screen Schedule flow the caller
/// receives the selected routine snapshot directly; other callers keep the
/// schedule-only detail navigation.
struct CalendarStrengthPickerView: View {
    let initialDate: Date
    var scheduleOnly: Bool = true
    let onFinished: () -> Void
    var onSelectChoice: ((RedesignScheduleChoice) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Query(filter: #Predicate<CustomRoutine> { $0.deletedAt == nil },
           sort: \CustomRoutine.name)
    private var customRoutines: [CustomRoutine]
    @State private var editorPresentation: RoutineEditorPresentation?

    var body: some View {
        List {
            Section {
                Button {
                    editorPresentation = .new
                } label: {
                    HStack(spacing: CadenceTheme.rowGap) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(CadenceTheme.accentText)
                            .frame(width: CadenceTheme.rowIconColumn)
                        Text("Create My Own Routine")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.accentText)
                    }
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.rowMinHeight, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("calendar.strength.create")
            }

            if !customRoutines.isEmpty {
                Section {
                    ForEach(customRoutines) { routine in
                        customRoutineRow(routine)
                    }
                } header: {
                    CadenceSectionHeader("Custom Routines")
                }
            }

            ForEach(WorkoutRoutineCatalog.all) { group in
                Section {
                    ForEach(group.plans) { plan in
                        routineRow(plan)
                    }
                } header: {
                    Text(LocalizedStringKey(group.info.groupName))
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("calendar.strength.picker")
        .sheet(item: $editorPresentation) { presentation in
            CustomRoutineEditorView(
                mode: presentation.mode,
                scheduleOnly: scheduleOnly,
                initialScheduleDate: initialDate,
                onScheduled: {
                    editorPresentation = nil
                    onFinished()
                })
        }
    }

    @ViewBuilder
    private func customRoutineRow(_ routine: CustomRoutine) -> some View {
        if onSelectChoice != nil {
            Button {
                guard let plan = try? CustomRoutineStore.plan(for: routine) else { return }
                select(plan)
            } label: {
                RoutineBrowserRow(name: routine.name,
                                  exerciseCount: routine.exerciseCount,
                                  isCustom: true)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendar.strength.custom.\(routine.id.uuidString)")
        } else {
            NavigationLink {
                CustomRoutineDetailView(
                    routineID: routine.id,
                    onStart: { _, _ in },
                    scheduleOnly: scheduleOnly,
                    initialScheduleDate: initialDate,
                    onScheduled: {
                        editorPresentation = nil
                        onFinished()
                    })
            } label: {
                RoutineBrowserRow(name: routine.name,
                                  exerciseCount: routine.exerciseCount,
                                  isCustom: true)
            }
            .accessibilityIdentifier("calendar.strength.custom.\(routine.id.uuidString)")
        }
    }

    @ViewBuilder
    private func routineRow(_ plan: WorkoutPlan) -> some View {
        if onSelectChoice != nil {
            Button {
                select(plan)
            } label: {
                RoutineBrowserRow(name: plan.name,
                                  exerciseCount: plan.items.count,
                                  isCustom: false)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendar.strength.routine.\(plan.id)")
        } else {
            NavigationLink {
                RoutineDetailView(
                    plan: plan,
                    scheduleOnly: scheduleOnly,
                    initialScheduleDate: initialDate,
                    onScheduled: onFinished)
            } label: {
                RoutineBrowserRow(name: plan.name,
                                  exerciseCount: plan.items.count,
                                  isCustom: false)
            }
            .accessibilityIdentifier("calendar.strength.routine.\(plan.id)")
        }
    }

    private func select(_ plan: WorkoutPlan) {
        guard let onSelectChoice,
              let choice = RedesignSchedulePresenter.strengthChoice(
                plan: plan,
                unit: settings.unit,
                warmupMinutes: settings.warmupMinutes,
                cooldownMinutes: settings.cooldownMinutes) else { return }
        Haptics.selection()
        onSelectChoice(choice)
        dismiss()
    }
}
