import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §5 P3 — the Exercises page (swipe left): the one workout-wide
/// rep scheme, today's exercises with their progress, tap to jump to one, and
/// Add exercise. Everything lives in ONE page-level ScrollView so the rep
/// scheme, the list, and both add buttons scroll together and are always
/// reachable. Removing an exercise: long-press a row (or Set Card's More); row
/// swipe actions can't be reached on a page of a horizontal pager.
struct WatchStrengthHomeView: View {
    let model: WatchStrengthFlowModel
    let onSelect: () -> Void
    /// The strength pager keeps this page alive, but only the visible page
    /// should recompute every exercise row on each logged set.
    var isVisible: Bool = true
    @State private var pendingExerciseID: UUID?
    @State private var exerciseToRemove: Exercise?
    /// Set when a long-press fires so the button's tap on finger-lift doesn't also navigate away.
    @State private var longPressHandled = false
    @State private var toastAddedName: String?
    @State private var showingRepScheme = false
    /// Cached per-exercise progress. Computing planned/completed sets inside a
    /// scrolling row repeatedly made the Lift page sluggish on watch hardware.
    @State private var rowPresentations: [UUID: WatchWorkoutExerciseRowPresentation] = [:]

    var body: some View {
        Group {
            if isVisible {
                content
            } else {
                Color.clear
            }
        }
    }

    private var content: some View {
        VStack(spacing: 2) {
            WatchPageHeader(title: "Exercises")
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    repSchemeSection
                    planRows
                }
                .padding(.horizontal, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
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
                        .font(WatchType.captionBold)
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
        .sheet(isPresented: $showingRepScheme) {
            repSchemeSheet
        }
        .alert("Remove \(exerciseToRemove?.name ?? "")?", isPresented: removeAlertBinding,
               presenting: exerciseToRemove) { exercise in
            Button("Remove exercise and its sets", role: .destructive) {
                WatchHaptics.delete()
                if let payload = model.deleteExercise(exercise) { WatchSyncSender.send(payload) }
                exerciseToRemove = nil
            }
            Button("Keep", role: .cancel) { exerciseToRemove = nil }
        }
    }

    /// The workout-wide default. Once an exercise has started it keeps its own
    /// scheme; the picker only changes the ladder for exercises not yet begun.
    private var repSchemeSection: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("Rep Scheme")
                .font(WatchType.captionSemibold)
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Button {
                WatchHaptics.tap()
                showingRepScheme = true
            } label: {
                HStack(spacing: 4) {
                    Text(repSchemeTitle)
                        .font(WatchType.bodySemibold)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(WatchType.captionSemibold)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 8)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(WatchTone.surface))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Rep Scheme"))
            .accessibilityValue(Text(repSchemeTitle))
            .accessibilityIdentifier("watchStrength.repScheme")
        }
    }

    private var repSchemeTitle: String {
        RepSchemePreset(ladder: model.currentRepScheme).title
    }

    private var repSchemeOptions: [RepSchemePreset] {
        var all = RepSchemePreset.all
        let current = model.currentRepScheme
        if !all.contains(where: { $0.ladder == current }) {
            all.append(RepSchemePreset(ladder: current))
        }
        return all
    }

    private var repSchemeSheet: some View {
        NavigationStack {
            List {
                ForEach(repSchemeOptions) { preset in
                    Button {
                        WatchHaptics.tap()
                        model.setRepScheme(preset.ladder)
                        showingRepScheme = false
                    } label: {
                        HStack {
                            Text(preset.title).font(WatchType.body)
                            Spacer(minLength: 4)
                            if preset.ladder == model.currentRepScheme {
                                Image(systemName: "checkmark")
                                    .font(WatchType.captionBold)
                                    .foregroundStyle(WatchTone.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchStrength.repScheme.\(preset.accessibilityID)")
                }
            }
            .navigationTitle("Rep Scheme")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { showingRepScheme = false }
                }
            }
        }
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

    @ViewBuilder
    private var planRows: some View {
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
        .foregroundStyle(WatchTone.primary)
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
        .foregroundStyle(WatchTone.primary)
        .accessibilityIdentifier("watchStrength.addExercise")
    }

    private var removeAlertBinding: Binding<Bool> {
        Binding(get: { exerciseToRemove != nil }, set: { if !$0 { exerciseToRemove = nil } })
    }

    private func row(_ exercise: Exercise) -> some View {
        // Use the cache built by `refreshRowPresentations`; never re-filter the
        // workout's sets inside a scrolling row.
        let presentation = rowPresentations[exercise.id] ?? WatchWorkoutExerciseRowPresentation(
            exerciseName: exercise.name, completedSetCount: 0, plannedSetCount: 0)
        return HStack(spacing: 8) {
            WatchExerciseProgressRing(presentation: presentation)
            HStack(spacing: 4) {
                Text(exercise.name.localizedExerciseName)
                    .font(WatchType.body)
                    .lineLimit(presentation.exerciseNameMaxLines, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if pendingExerciseID == exercise.id { ProgressView().controlSize(.mini) }
            }
        }
        .frame(minHeight: 44, alignment: .leading)
        .padding(.vertical, 1)
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
        .background(RoundedRectangle(cornerRadius: 12)
            .fill(isCurrent(exercise) ? WatchTone.accentSoft : WatchTone.surface))
        .overlay(RoundedRectangle(cornerRadius: 12)
            .stroke(isCurrent(exercise) ? WatchTone.accent : Color.clear, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presentation.accessibilityLabel)
        .accessibilityAddTraits(isCurrent(exercise) ? .isSelected : [])
    }

    private func isCurrent(_ exercise: Exercise) -> Bool {
        if case .keypad(let current) = model.stage { return current.id == exercise.id }
        return false
    }
}
