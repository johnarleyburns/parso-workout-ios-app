import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Full inline workout editor for Calendar's Edit schedule sheet. Exercises
/// and set rows sit at the page's top level with the same margins as the name
/// and schedule controls — no extra inset card wrapper.
struct CalendarWorkoutContentEditor: View {
    @Binding var model: CalendarEditableWorkout
    var yogaCatalog: YogaCatalog?

    var body: some View {
        switch model.content {
        case .strength:
            CalendarStrengthWorkoutEditor(plan: strengthBinding)
        case .cardio:
            CalendarCardioWorkoutEditor(type: cardioBinding)
        case .yoga:
            CalendarYogaWorkoutEditor(payload: yogaBinding, catalog: yogaCatalog)
        }
    }

    private var strengthBinding: Binding<EditablePlan> {
        Binding(get: { model.strengthPlan ?? EditablePlan.empty(warmup: 0, cooldown: 0) },
                set: { model.strengthPlan = $0 })
    }

    private var cardioBinding: Binding<CardioType> {
        Binding(get: { model.cardioType ?? .other },
                set: { model.cardioType = $0 })
    }

    private var yogaBinding: Binding<CustomYogaRoutinePayload> {
        Binding(get: { model.yogaPayload ?? CustomYogaRoutinePayload(title: model.title) },
                set: { model.yogaPayload = $0 })
    }
}

struct CalendarStrengthWorkoutEditor: View {
    @Binding var plan: EditablePlan
    @Environment(AppSettings.self) private var settings
    @State private var pickerPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: CadenceTheme.cardContentGap) {
                Stepper("Warm-up: \(plan.warmupMinutes) min", value: $plan.warmupMinutes, in: 0...60)
                    .cadenceFont(.body)
                Stepper("Cool-down: \(plan.cooldownMinutes) min", value: $plan.cooldownMinutes, in: 0...60)
                    .cadenceFont(.body)
            }
            .accessibilityIdentifier("calendar.edit.warmupCooldown")

            if plan.exercises.isEmpty {
                Text("No exercises yet")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }

            ForEach($plan.exercises) { $exercise in
                let exerciseID = exercise.id
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        TextField("Exercise name", text: $exercise.name)
                            .cadenceFont(.bodySemibold)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("calendar.edit.exercise.\(exerciseID.uuidString)")
                        Button(role: .destructive) {
                            removeExercise(exerciseID)
                        } label: {
                            Image(systemName: "trash")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Remove exercise"))
                        .accessibilityIdentifier("calendar.edit.removeExercise.\(exerciseID.uuidString)")
                    }
                    ForEach($exercise.sets) { $set in
                        HStack(spacing: 8) {
                            Stepper("Reps: \(set.targetReps)",
                                    value: $set.targetReps, in: 1...100)
                                .cadenceFont(.caption)
                            TextField("Weight", text: weightText(for: $set))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .textFieldStyle(.roundedBorder)
                                .frame(maxWidth: 96)
                                .accessibilityIdentifier("calendar.edit.weight.\(set.id.uuidString)")
                            Text(settings.unit.abbreviation)
                                .cadenceFont(.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                            Button(role: .destructive) {
                                removeSet(set.id, from: exerciseID)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .frame(minWidth: 36, minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .disabled(exercise.sets.count <= 1)
                            .accessibilityLabel(Text("Remove set"))
                            .accessibilityIdentifier("calendar.edit.removeSet.\(set.id.uuidString)")
                        }
                    }
                    Button {
                        addSet(to: exerciseID)
                    } label: {
                        Label("Add Set", systemImage: "plus")
                            .cadenceFont(.caption)
                    }
                    .buttonStyle(.borderless)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .accessibilityIdentifier("calendar.edit.addSet.\(exerciseID.uuidString)")
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("calendar.edit.exerciseRow.\(exerciseID.uuidString)")
            }

            Button {
                pickerPresented = true
            } label: {
                Label("Add Exercise", systemImage: "plus")
                    .frame(maxWidth: .infinity, minHeight: CadenceTheme.actionMinHeight)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .accessibilityIdentifier("calendar.edit.addExercise")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("calendar.edit.strength")
        .sheet(isPresented: $pickerPresented) {
            ExercisePickerView(action: .add, directPick: true) { exercise in
                plan.exercises.append(EditableExercise(
                    name: exercise.name,
                    sets: [EditableSet(targetReps: 8, targetWeight: nil)],
                    notes: ""))
                pickerPresented = false
            }
        }
    }

    private func removeExercise(_ id: UUID) {
        plan.exercises.removeAll { $0.id == id }
    }

    private func removeSet(_ setID: UUID, from exerciseID: UUID) {
        guard let index = plan.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        plan.exercises[index].sets.removeAll { $0.id == setID }
    }

    private func addSet(to exerciseID: UUID) {
        guard let index = plan.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        let last = plan.exercises[index].sets.last
        plan.exercises[index].sets.append(EditableSet(
            targetReps: last?.targetReps ?? 8, targetWeight: last?.targetWeight))
    }

    private func weightText(for set: Binding<EditableSet>) -> Binding<String> {
        Binding(
            get: {
                guard let kg = set.wrappedValue.targetWeight else { return "" }
                return Format.weightValue(kg, unit: settings.unit, decimals: 1)
            },
            set: { text in
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    set.wrappedValue.targetWeight = nil
                    return
                }
                let normalized = trimmed.replacingOccurrences(of: ",", with: ".")
                set.wrappedValue.targetWeight = Double(normalized).map {
                    WorkoutMath.canonical($0, from: settings.unit)
                }
            })
    }
}

struct CalendarCardioWorkoutEditor: View {
    @Binding var type: CardioType

    var body: some View {
        Picker("Activity", selection: $type) {
            ForEach(CardioType.allCases) { cardio in
                Label(cardio.displayName, systemImage: cardio.symbol).tag(cardio)
            }
        }
        .accessibilityIdentifier("calendar.edit.cardioType")
    }
}

struct CalendarYogaWorkoutEditor: View {
    @Binding var payload: CustomYogaRoutinePayload
    let catalog: YogaCatalog?
    @State private var pickerPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if payload.steps.isEmpty {
                Text("No asanas yet")
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
            }
            ForEach($payload.steps) { $step in
                RoutineReorderRow(
                    canMoveUp: payload.steps.first?.id != step.id,
                    canMoveDown: payload.steps.last?.id != step.id,
                    moveUpIdentifier: "calendar.edit.moveUp.\(step.id.uuidString)",
                    moveDownIdentifier: "calendar.edit.moveDown.\(step.id.uuidString)",
                    onMoveUp: { moveStep(step.id, by: -1) },
                    onMoveDown: { moveStep(step.id, by: 1) }) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(poseName(step.poseID))
                            .cadenceFont(.bodySemibold)
                        Stepper(value: $step.holdSeconds, in: 1...600) {
                            Text("Hold: \(step.holdSeconds) sec").monospacedDigit()
                        }
                        .cadenceFont(.caption)
                        .accessibilityIdentifier("calendar.edit.hold.\(step.id.uuidString)")
                    }
                }
            }
            if let catalog {
                Button {
                    pickerPresented = true
                } label: {
                    Label("Add Asana", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadenceSecondaryButtonStyle())
                .accessibilityIdentifier("calendar.edit.addAsana")
                .sheet(isPresented: $pickerPresented) {
                    YogaPosePickerView(catalog: catalog) { pose in
                        payload.steps.append(CustomYogaRoutineStep(
                            poseID: pose.id,
                            holdSeconds: max(1, pose.defaultHoldSeconds)))
                        pickerPresented = false
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("calendar.edit.yoga")
    }

    private func moveStep(_ id: UUID, by offset: Int) {
        var steps = payload.steps
        moveIdentifiedElement(&steps, id: id, by: offset)
        payload.steps = steps
    }

    private func poseName(_ poseID: String) -> String {
        catalog?.pose(poseID)?.englishName ?? poseID
    }
}
