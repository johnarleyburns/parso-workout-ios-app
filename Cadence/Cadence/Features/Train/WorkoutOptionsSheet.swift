import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// The workout overflow, presented as a stable sheet instead of a toolbar
/// `Menu`. A `Menu` is re-created with the live view and was flashing on every
/// timer tick; a sheet also gives the full-height list the actions need.
enum WorkoutOptionsAction: Hashable {
    case volumeSummary
    case partners
    case equipment
    case settings
    case hrInfo
    case coolDown
    case saveHealth
    case finish
    case delete
}

struct WorkoutOptionsSheet: View {
    let plan: WorkoutPlan?
    let isActive: Bool
    let healthSaved: Bool
    let hasSets: Bool
    let hasContexts: Bool
    let onSelect: (WorkoutOptionsAction) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Workout") {
                    Button {
                        onSelect(.volumeSummary)
                    } label: {
                        Label("Volume Summary", systemImage: "chart.bar.xaxis")
                    }
                    .disabled(!hasContexts)
                    .accessibilityIdentifier("session.volumeSummary")

                    if let plan {
                        NavigationLink {
                            RoutineDetailView(plan: plan)
                        } label: {
                            Label("Workout details", systemImage: "info.circle")
                        }
                        .accessibilityIdentifier("session.info")
                    }

                    Button {
                        onSelect(.partners)
                    } label: {
                        Label("Partners", systemImage: "person.2")
                    }
                    .accessibilityIdentifier("session.partners.menu")

                    Button {
                        onSelect(.settings)
                    } label: {
                        Label("Workout settings", systemImage: "gearshape")
                    }
                    .accessibilityIdentifier("session.workoutSettings")

                    Button {
                        onSelect(.equipment)
                    } label: {
                        Label("Restrict Equipment", systemImage: "checklist")
                    }
                    .accessibilityIdentifier("session.restrictEquipment")

                    Button {
                        onSelect(.hrInfo)
                    } label: {
                        Label("Receiving live HR", systemImage: "heart.text.square")
                    }
                    .accessibilityIdentifier("session.hrInfo")
                }

                if isActive {
                    Section("Session") {
                        Button {
                            onSelect(.coolDown)
                        } label: {
                            Label("Start Cool Down", systemImage: "figure.cooldown")
                        }
                        .accessibilityIdentifier("session.startCoolDown")

                        Button {
                            onSelect(.saveHealth)
                        } label: {
                            Label(healthSaved ? "Saved to Apple Health" : "Save to Apple Health",
                                  systemImage: healthSaved ? "checkmark.circle.fill" : "heart.text.square")
                        }
                        .disabled(!hasSets)
                        .accessibilityIdentifier("session.saveHealth")
                    }
                } else {
                    Section("Session") {
                        Button {
                            onSelect(.saveHealth)
                        } label: {
                            Label(healthSaved ? "Saved to Apple Health" : "Save to Apple Health",
                                  systemImage: healthSaved ? "checkmark.circle.fill" : "heart.text.square")
                        }
                        .disabled(!hasSets)
                        .accessibilityIdentifier("session.saveHealth")
                    }
                }

                Section {
                    Button(role: .destructive) {
                        onSelect(.delete)
                    } label: {
                        Label("Delete workout", systemImage: "trash")
                    }
                    .accessibilityIdentifier("session.deleteWorkout")
                }

                if isActive {
                    Section {
                        Button {
                            onSelect(.finish)
                        } label: {
                            Label("Finish", systemImage: "checkmark.circle.fill")
                                .frame(maxWidth: .infinity, minHeight: CadenceTheme.hitTarget)
                        }
                        .accessibilityIdentifier("workout.end")
                    }
                }
            }
            .navigationTitle("Workout options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    CadenceToolbarIconButton(systemImage: "checkmark", label: "Done") { dismiss() }
                        .accessibilityIdentifier("session.menu.done")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("session.menu.sheet")
    }
}
