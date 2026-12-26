import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The pre-workout rep-scheme step. Reps are chosen here, before the first set,
/// so the live workout no longer carries a rep-scheme setting.
struct RepSchemePicker: View {
    let plan: WorkoutPlan?
    let onStart: (WorkoutPlan, [Int]) -> Void
    var onSelect: (([Int]) -> Void)? = nil
    var current: [Int]? = nil
    @Environment(AppModel.self) private var model

    private let presets = RepSchemePreset.all

    init(plan: WorkoutPlan, onStart: @escaping (WorkoutPlan, [Int]) -> Void) {
        self.plan = plan
        self.onStart = onStart
    }

    /// Selection mode used by the plan editor: choose a ladder without
    /// starting a workout.
    init(current: [Int], onSelect: @escaping ([Int]) -> Void) {
        self.plan = nil
        self.onStart = { _, _ in }
        self.onSelect = onSelect
        self.current = current
    }

    private func choose(_ ladder: [Int]) {
        if let onSelect {
            onSelect(ladder)
        } else if let plan {
            model.heartRateStart.commit()
            onStart(plan, ladder)
        }
    }

    var body: some View {
        List {
            // Choosing a scheme starts the workout, so heart rate comes first.
            if plan != nil { Section { HeartRateStartSection(type: nil) } }
            Section {
                ForEach(presets) { preset in
                    Button {
                        choose(preset.ladder)
                    } label: {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Image(systemName: "list.number")
                                .frame(width: CadenceTheme.rowIconColumn)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                Text(preset.title)
                                    .cadenceFont(.bodySemibold)
                                    .foregroundStyle(CadenceTheme.textPrimary)
                                Text(verbatim: preset.ladder.map(String.init).joined(separator: " · "))
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                            }
                            Spacer(minLength: 0)
                            if preset.ladder == current {
                                Image(systemName: "checkmark")
                                    .cadenceFont(.captionSemibold)
                                    .foregroundStyle(CadenceTheme.accentText)
                                    .accessibilityLabel("Selected")
                            }
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(preset.accessibilityID)
                    .accessibilityAddTraits(preset.ladder == current ? .isSelected : [])
                    .accessibilityHint(onSelect == nil
                        ? "Starts the workout with this set and rep scheme"
                        : "Applies this set and rep scheme")
                }
                NavigationLink {
                    if let onSelect {
                        CustomRepEditor(initial: current ?? [], onSelect: onSelect)
                    } else if let plan {
                        CustomRepEditor(plan: plan, onStart: onStart)
                    }
                } label: {
                    Label("Custom…", systemImage: "slider.horizontal.3")
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                }
                .accessibilityIdentifier("repScheme.custom")
            } header: {
                CadenceSectionHeader("Choose a set & rep scheme")
            } footer: {
                if let plan {
                    Text("The scheme applies to every movement in \(plan.name).")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .heartRateStartPage(nil, isActive: plan != nil)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle(plan?.name ?? String(localized: "Rep structure"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CustomRepEditor: View {
    let plan: WorkoutPlan?
    let onStart: (WorkoutPlan, [Int]) -> Void
    var onSelect: (([Int]) -> Void)? = nil

    @State private var reps: [Int] = [12, 10, 8]
    @Environment(AppModel.self) private var model

    init(plan: WorkoutPlan, onStart: @escaping (WorkoutPlan, [Int]) -> Void) {
        self.plan = plan
        self.onStart = onStart
        _reps = State(initialValue: [12, 10, 8])
    }

    init(initial: [Int], onSelect: @escaping ([Int]) -> Void) {
        self.plan = nil
        self.onStart = { _, _ in }
        self.onSelect = onSelect
        _reps = State(initialValue: initial.isEmpty ? [12, 10, 8] : initial)
    }

    private func save() {
        if let onSelect {
            onSelect(reps)
        } else if let plan {
            model.heartRateStart.commit()
            onStart(plan, reps)
        }
    }

    var body: some View {
        List {
            Section {
                ForEach(Array(reps.enumerated()), id: \.offset) { idx, _ in
                    Stepper(value: Binding(get: { reps[idx] },
                                           set: { reps[idx] = min(100, max(1, $0)) }), in: 1...100) {
                        HStack(spacing: CadenceTheme.rowGap) {
                            Text("Set \(idx + 1)")
                                .cadenceFont(.body)
                            Spacer(minLength: 0)
                            Text("\(reps[idx])")
                                .cadenceFont(.bodySemibold)
                                .monospacedDigit()
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                        .frame(minHeight: CadenceTheme.rowMinHeight)
                    }
                    .accessibilityIdentifier("customRep.\(idx)")
                }
                HStack(spacing: CadenceTheme.rowGap) {
                    Button {
                        reps.append(reps.last ?? 8)
                    } label: {
                        Label("Add set", systemImage: "plus.circle")
                            .frame(minHeight: CadenceTheme.hitTarget)
                    }
                    .accessibilityIdentifier("customRep.add")
                    Spacer(minLength: 0)
                    Button(role: .destructive) {
                        if reps.count > 1 { reps.removeLast() }
                    } label: {
                        Label("Remove", systemImage: "minus.circle")
                            .frame(minHeight: CadenceTheme.hitTarget)
                    }
                    .disabled(reps.count <= 1)
                    .accessibilityIdentifier("customRep.remove")
                }
                .buttonStyle(.borderless)
            } header: {
                CadenceSectionHeader("Reps per set")
            } footer: {
                Text(verbatim: reps.map(String.init).joined(separator: " · "))
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityIdentifier("customRep.preview")
            }
            if plan != nil { Section { HeartRateStartSection(type: nil) } }
            Section {
                Button {
                    save()
                } label: {
                    Label(onSelect == nil ? "Start" : "Save", systemImage: onSelect == nil ? "play.fill" : "checkmark")
                        .frame(maxWidth: .infinity, minHeight: CadenceTheme.actionMinHeight)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("customRep.start")
            } footer: {
                if let plan {
                    Text("The scheme applies to every movement in \(plan.name).")
                        .cadenceFont(.caption)
                        .foregroundStyle(CadenceTheme.textSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .heartRateStartPage(nil, isActive: plan != nil)
        .background(CadenceTheme.groupedSurface.ignoresSafeArea())
        .navigationTitle("Custom")
        .navigationBarTitleDisplayMode(.inline)
    }
}
