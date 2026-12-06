import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 P3 — the Plan page (swipe left): today's exercises with their progress, tap to
/// jump to one, and Add exercise. Removing an exercise: long-press a row (or Set Card's More); row swipe
/// actions can't be reached on a page of a horizontal pager (the swipe turns the page).
struct WatchStrengthHomeView: View {
    let model: WatchStrengthFlowModel
    let onSelect: () -> Void
    @State private var pendingExerciseID: UUID?
    @State private var exerciseToRemove: Exercise?
    /// Set when a long-press fires so the button's tap on finger-lift doesn't also navigate away.
    @State private var longPressHandled = false
    @State private var toastAddedName: String?
    /// Cached per-exercise progress. Computing planned/completed sets inside a
    /// scrolling row repeatedly made the Lift page sluggish on watch hardware.
    @State private var rowPresentations: [UUID: WatchWorkoutExerciseRowPresentation] = [:]

    var body: some View {
        planList
    }

    private var planList: some View {
        VStack(alignment: .leading, spacing: 2) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Rep Scheme")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                Picker("Rep Scheme", selection: Binding(
                    get: { model.currentRepScheme },
                    set: { model.setRepScheme($0) })) {
                    ForEach(repSchemeOptions) { preset in
                        Text(preset.title).tag(preset.ladder)
                    }
                }
                .pickerStyle(.navigationLink)
                .labelsHidden()
                .accessibilityIdentifier("watchStrength.repScheme")
            }
            .padding(.horizontal, 4)
            Text("Exercises")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .accessibilityAddTraits(.isHeader)
            planItems
        }
        // Keep the same navigation chrome as the rest/set pages. Hiding the bar
        // here made the list jump upward when swiping over from Rest.
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        // Transient toast instead of a List row: a conditionally-inserted row
        // shifted the whole exercise list up/down whenever an exercise was
        // added, which read as a layout "flash." Mirrors the Set Card's
        // "last time" toast (WatchSetKeypadView.swift).
        .overlay(alignment: .top) {
            if let toastAddedName {
                Button {
                    model.lastAddedExerciseName = nil
                    withAnimation { self.toastAddedName = nil }
                } label: {
                    Label("Added \(toastAddedName)", systemImage: "checkmark.circle.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(.regularMaterial))
                }
                .buttonStyle(.plain)
                .transition(.opacity)
                .accessibilityIdentifier("watchStrength.exerciseAdded")
                .accessibilityHint("Double tap to dismiss")
            }
        }
        .task(id: model.lastAddedExerciseName) {
            guard let added = model.lastAddedExerciseName else { toastAddedName = nil; return }
            withAnimation { toastAddedName = added }
            AccessibilityNotification.Announcement("Added \(added)").post()
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            model.lastAddedExerciseName = nil
            withAnimation { toastAddedName = nil }
        }
        .onChange(of: model.setCount, initial: true) { _, _ in refreshRowPresentations() }
        .onChange(of: model.repSchemeRevision) { _, _ in refreshRowPresentations() }
        .onChange(of: model.exerciseList.count) { _, _ in refreshRowPresentations() }
        .onChange(of: model.partners.count) { _, _ in refreshRowPresentations() }
        .onChange(of: model.stage) { _, _ in refreshRowPresentations() }
    }

    private var repSchemeOptions: [RepSchemePreset] {
        var all = RepSchemePreset.all
        let current = model.currentRepScheme
        if !all.contains(where: { $0.ladder == current }) {
            all.append(RepSchemePreset(ladder: current))
        }
        return all
    }

    private func refreshRowPresentations() {
        var next: [UUID: WatchWorkoutExerciseRowPresentation] = [:]
        next.reserveCapacity(model.exerciseList.count)
        for item in model.exerciseList {
            next[item.exercise.id] = WatchWorkoutExerciseRowPresentation(
                exerciseName: item.exercise.name,
                completedSetCount: model.completedWorkingSets(for: item.exercise),
                plannedSetCount: model.plannedWorkingSets(for: item.exercise).count)
        }
        rowPresentations = next
    }

    private var planItems: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 4) {
                ForEach(model.exerciseList, id: \.exercise.persistentModelID) { item in
                    Button {
                        if longPressHandled { longPressHandled = false; return }
                        WatchHaptics.tap()
                        pendingExerciseID = item.exercise.id
                        DispatchQueue.main.async {
                            model.startLogSet(for: item.exercise)
                            pendingExerciseID = nil
                            onSelect()
                        }
                    } label: {
                        row(item.exercise)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchStrength.exercise.\(item.exercise.name)")
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
                        WatchHaptics.tap()
                        longPressHandled = true
                        exerciseToRemove = item.exercise
                        // If no tap follows the long-press, don't swallow the user's next real tap.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { longPressHandled = false }
                    })
                    .accessibilityAction(named: Text("Remove exercise")) { exerciseToRemove = item.exercise }
                }

                Button {
                    WatchHaptics.tap()
                    model.goToAddExercise(mode: .find)
                    onSelect()
                } label: {
                    Label("Find Exercise", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.findExercise")

                Button {
                    WatchHaptics.tap()
                    model.goToAddExercise(mode: .coach)
                    onSelect()
                } label: {
                    Label("Coach's Pick", systemImage: "wand.and.stars")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.addExercise")
            }
            .padding(.horizontal, 4)
        }
        .alert("Remove \(exerciseToRemove?.name ?? "")?", isPresented: removeAlertBinding, presenting: exerciseToRemove) { exercise in
            Button("Remove exercise and its sets", role: .destructive) {
                WatchHaptics.delete()
                if let payload = model.deleteExercise(exercise) { WatchSyncSender.send(payload) }
                exerciseToRemove = nil
            }
            Button("Keep", role: .cancel) { exerciseToRemove = nil }
        }
    }

    private var removeAlertBinding: Binding<Bool> {
        Binding(get: { exerciseToRemove != nil }, set: { if !$0 { exerciseToRemove = nil } })
    }

    private func row(_ exercise: Exercise) -> some View {
        let presentation = rowPresentations[exercise.id] ?? WatchWorkoutExerciseRowPresentation(
            exerciseName: exercise.name,
            completedSetCount: model.completedWorkingSets(for: exercise),
            plannedSetCount: model.plannedWorkingSets(for: exercise).count
        )
        return HStack(spacing: 8) {
            WatchExerciseProgressRing(presentation: presentation)
            HStack(spacing: 4) {
                Text(exercise.name.localizedExerciseName)
                    .font(.footnote.weight(.medium))
                    .lineLimit(presentation.exerciseNameMaxLines, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if pendingExerciseID == exercise.id { ProgressView().controlSize(.mini) }
            }
        }
        .frame(minHeight: 32, alignment: .leading)
        .padding(.vertical, 1)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .background(RoundedRectangle(cornerRadius: 12)
            .fill(isCurrent(exercise) ? WatchTone.accentSoft : WatchTone.surface))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presentation.accessibilityLabel)
    }

    private func isCurrent(_ exercise: Exercise) -> Bool {
        if case .keypad(let current) = model.stage { return current.id == exercise.id }
        return false
    }
}
