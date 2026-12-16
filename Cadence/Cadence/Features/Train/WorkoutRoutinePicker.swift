import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// "Use a Workout Routine" picker for the empty Quick Lift state. Every routine
/// comes from free-exercise-db++'s evidence-annotated routine library; each
/// family keeps a tappable "The science" link and an Info sheet with its
/// citations and evidence caveat.
struct WorkoutRoutinePicker: View {
    let onPick: (WorkoutPlan) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var infoGroup: RoutineInfo?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Choose a routine to load its exercises as planned cards.")
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } footer: {
                    Text("Exercises come from free-exercise-db++ and every routine links to the studies behind it.")
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                ForEach(WorkoutRoutineCatalog.all) { group in
                    Section {
                        ForEach(group.plans) { plan in
                            routineRow(plan, group: group)
                        }
                        CoachSourcesLink(citationIds: group.info.citations.map(\.id),
                                         identifier: "routine.sources.\(group.id)")
                    } header: {
                        Text(LocalizedStringKey(group.info.groupName))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(CadenceTheme.groupedSurface.ignoresSafeArea())
            .navigationTitle("Workout Routines")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CadenceToolbarIconButton(systemImage: "xmark", label: "Cancel") { dismiss() }
                        .accessibilityIdentifier("routinePicker.cancel")
                }
            }
            .sheet(item: $infoGroup) { info in
                RoutineInfoSheet(info: info)
            }
        }
        .accessibilityIdentifier("routinePicker")
    }

    private func routineRow(_ plan: WorkoutPlan, group: WorkoutRoutineGroup) -> some View {
        HStack(spacing: CadenceTheme.rowGap) {
            Button {
                onPick(plan)
                dismiss()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.name)
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(plan.movementNames.count) exercises")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("routine.pick.\(plan.id)")
            .accessibilityHint("Loads this routine into the workout")

            Button {
                infoGroup = group.info
            } label: {
                Image(systemName: "info.circle")
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minWidth: CadenceTheme.hitTarget,
                           minHeight: CadenceTheme.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("routine.info.\(plan.id)")
            .accessibilityLabel("Routine details and science")
        }
    }
}
