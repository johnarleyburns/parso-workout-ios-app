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
    case delete
}

struct WorkoutOptionsSheet: View {
    let plan: WorkoutPlan?
    let isActive: Bool
    let healthSaved: Bool
    let hasSets: Bool
    let hasContexts: Bool
    let repScheme: [Int]
    let onRepSchemeChange: ([Int]) -> Void
    let onSelect: (WorkoutOptionsAction) -> Void

    @Environment(\.dismiss) private var dismiss

    private var repSchemeOptions: [RepSchemePreset] {
        var all = RepSchemePreset.all
        if !all.contains(where: { $0.ladder == repScheme }) {
            all.append(RepSchemePreset(ladder: repScheme))
        }
        return all
    }

    private var repSchemeTitle: String {
        repSchemeOptions.first(where: { $0.ladder == repScheme })?.title
            ?? repScheme.map(String.init).joined(separator: "·")
    }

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
                            RoutineDetailView(plan: plan, onEditorStart: { _ in })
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
                }

                Section("Planning") {
                    Menu {
                        ForEach(repSchemeOptions) { preset in
                            Button {
                                onRepSchemeChange(preset.ladder)
                            } label: {
                                if preset.ladder == repScheme {
                                    Label(preset.title, systemImage: "checkmark")
                                } else {
                                    Text(preset.title)
                                }
                            }
                        }
                    } label: {
                        Label("Rep scheme: \(repSchemeTitle)", systemImage: "repeat")
                    }
                    .accessibilityIdentifier("session.repScheme.menu")
                }

                Section("Preferences") {
                    Button {
                        onSelect(.equipment)
                    } label: {
                        Label("Restrict Equipment", systemImage: "checklist")
                    }
                    .accessibilityIdentifier("session.restrictEquipment")

                    Button {
                        onSelect(.settings)
                    } label: {
                        Label("Workout settings", systemImage: "gearshape")
                    }
                    .accessibilityIdentifier("session.workoutSettings")

                    Button {
                        onSelect(.hrInfo)
                    } label: {
                        Label("Receiving live HR", systemImage: "heart.text.square")
                    }
                    .accessibilityIdentifier("session.hrInfo")
                }

                Section("Session") {
                    if isActive {
                        Button {
                            onSelect(.coolDown)
                        } label: {
                            Label("Start Cool Down", systemImage: "figure.cooldown")
                        }
                        .accessibilityIdentifier("session.startCoolDown")
                    }

                    Button {
                        onSelect(.saveHealth)
                    } label: {
                        Label(healthSaved ? "Saved to Apple Health" : "Save to Apple Health",
                              systemImage: healthSaved ? "checkmark.circle.fill" : "heart.text.square")
                    }
                    .disabled(!hasSets)
                    .accessibilityIdentifier("session.saveHealth")

                    Button(role: .destructive) {
                        onSelect(.delete)
                    } label: {
                        Label("Delete workout", systemImage: "trash")
                    }
                    .accessibilityIdentifier("session.deleteWorkout")
                }
            }
            .navigationTitle("Workout options")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityIdentifier("session.menu.done")
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("session.menu.sheet")
    }
}
