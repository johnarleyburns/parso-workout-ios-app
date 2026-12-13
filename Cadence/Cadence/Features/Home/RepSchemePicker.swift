import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The pre-workout rep-scheme step. Reps are chosen here, before the first set,
/// so the live workout no longer carries a rep-scheme setting.
struct RepSchemePicker: View {
    let plan: WorkoutPlan
    let onStart: (WorkoutPlan, [Int]) -> Void

    private let presets = RepSchemePreset.all

    var body: some View {
        List {
            Section {
                ForEach(presets) { preset in
                    Button {
                        onStart(plan, preset.ladder)
                    } label: {
                        Label(preset.title, systemImage: "list.number")
                            .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.listRowMinHeight),
                                   alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(preset.accessibilityID)
                    .accessibilityHint("Starts the workout with this set and rep scheme")
                }
                NavigationLink {
                    CustomRepEditor(plan: plan, onStart: onStart)
                } label: {
                    Label("Custom…", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("repScheme.custom")
            } header: {
                Text("Choose a set & rep scheme")
            } footer: {
                Text("The scheme applies to every movement in \(plan.name).")
            }
        }
        .navigationTitle(plan.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CustomRepEditor: View {
    let plan: WorkoutPlan
    let onStart: (WorkoutPlan, [Int]) -> Void

    @State private var reps: [Int] = [12, 10, 8]

    var body: some View {
        List {
            Section("Reps per set") {
                ForEach(Array(reps.enumerated()), id: \.offset) { idx, _ in
                    Stepper(value: Binding(get: { reps[idx] },
                                           set: { reps[idx] = $0 }), in: 1...100) {
                        HStack {
                            Text("Set \(idx + 1)")
                            Spacer()
                            Text("\(reps[idx])").monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("customRep.\(idx)")
                }
                HStack {
                    Button {
                        reps.append(reps.last ?? 8)
                    } label: { Label("Add set", systemImage: "plus.circle") }
                        .accessibilityIdentifier("customRep.add")
                    Spacer()
                    Button(role: .destructive) {
                        if reps.count > 1 { reps.removeLast() }
                    } label: { Label("Remove", systemImage: "minus.circle") }
                        .disabled(reps.count <= 1)
                        .accessibilityIdentifier("customRep.remove")
                }
                .buttonStyle(.borderless)
            }
            Section {
                Button {
                    onStart(plan, reps)
                } label: {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity, minHeight: CGFloat(LayoutMetrics.actionButtonHeight))
                }
                .accessibilityIdentifier("customRep.start")
            }
        }
        .navigationTitle("Custom")
        .navigationBarTitleDisplayMode(.inline)
    }
}
