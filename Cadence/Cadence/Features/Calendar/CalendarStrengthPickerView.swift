import SwiftUI
import SwiftData
import CadenceCore
import CadencePhoneFeatures

/// Existing strength routines plus Create My Own Routine, reused inside the
/// Calendar schedule flow. Choosing a routine opens the shared detail/builder
/// in schedule-only mode with the Schedule checkbox forced on.
struct CalendarStrengthPickerView: View {
    let initialDate: Date
    var scheduleOnly: Bool = true
    let onFinished: () -> Void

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
                } header: {
                    CadenceSectionHeader("Custom Routines")
                }
            }

            ForEach(WorkoutRoutineCatalog.all) { group in
                Section {
                    ForEach(group.plans) { plan in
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
}
