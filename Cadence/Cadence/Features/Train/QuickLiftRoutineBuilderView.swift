import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The builder's first decision: start empty, or copy any installed or saved
/// routine. Choosing a copy carries the plan by value into the editor.
struct RoutineBuilderStartChoiceView: View {
    let customRoutines: [CustomRoutine]
    let onChoose: (RoutineEditorPresentation) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        onChoose(.new)
                    } label: {
                        Label("Start from an empty routine", systemImage: "square.dashed")
                            .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.listRowMinHeight),
                                   alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routineBuilder.empty")
                }

                Section("Start from a copy") {
                    ForEach(customRoutines) { routine in
                        if let plan = try? CustomRoutineStore.plan(for: routine) {
                            Button {
                                onChoose(.copy(plan))
                            } label: {
                                RoutineBrowserRow(name: plan.name,
                                                  exerciseCount: plan.items.count,
                                                  isCustom: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("routineBuilder.copy.custom.\(routine.id.uuidString)")
                        }
                    }

                    ForEach(WorkoutRoutineCatalog.all) { group in
                        ForEach(group.plans) { plan in
                            Button {
                                onChoose(.copy(plan))
                            } label: {
                                RoutineBrowserRow(name: plan.name,
                                                  exerciseCount: plan.items.count,
                                                  isCustom: false)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("routineBuilder.copy.routine.\(plan.id)")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Create My Own Routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("routineBuilder.choice.cancel")
                }
            }
            .accessibilityIdentifier("routineBuilder.choice")
        }
    }
}
