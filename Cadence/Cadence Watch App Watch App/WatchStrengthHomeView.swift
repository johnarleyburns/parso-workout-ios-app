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
    /// Present when the list is shown as its own face from the Summary link.
    var onDismiss: (() -> Void)? = nil
    /// The strength pager keeps this page alive, but only the visible page
    /// should recompute every exercise row on each logged set.
    var isVisible: Bool = true
    @State private var pendingExerciseID: UUID?
    @State private var exerciseToRemove: Exercise?
    /// Set when a long-press fires so the button's tap on finger-lift doesn't also navigate away.
    @State private var longPressHandled = false
    @State private var toastAddedName: String?
    @State private var showingRepScheme = false
    @State private var showingAddMenu = false
    @State private var showingAddPicker = false
    @State private var showingMuscles = false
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
        .watchScreenTitle("Exercises", showsBack: false)
    }

    private var content: some View {
        VStack(spacing: 2) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    musclesSection
                    planRows
                    repSchemeSection
                    if let onDismiss {
                        WatchBackButton(action: onDismiss)
                            .accessibilityIdentifier("watchStrength.exercises.dismiss")
                    }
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
                        .watchCaptionBold()
                        .foregroundStyle(.green)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(.regularMaterial))
                }
                .buttonStyle(.watchTap)
                .transition(.opacity)
                .accessibilityIdentifier("watchStrength.exerciseAdded")
                .accessibilityHint("Double tap to dismiss")
            }
        }
        .task(id: model.lastAddedExerciseName) {
            guard let added = model.lastAddedExerciseName else { toastAddedName = nil; return }
            withAnimation { toastAddedName = added }
            AccessibilityNotification.Announcement(String(localized: "Added \(added)")).post()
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
        .sheet(isPresented: $showingMuscles) {
            NavigationStack { WatchWorkoutMusclesView(model: model) }
        }
        .sheet(isPresented: $showingAddMenu) {
            NavigationStack {
                WatchAddExerciseMenuView(
                    existingNames: model.suggestionActiveExerciseNames,
                    onFind: {
                        requestAddPicker(.find)
                    },
                    onCoach: {
                        requestAddPicker(.coach)
                    },
                    onCreateCustom: { name, attribution in
                        model.createAndAddExercise(named: name, attribution: attribution)
                    },
                    onBack: { showingAddMenu = false })
            }
        }
        .fullScreenCover(isPresented: $showingAddPicker) {
            NavigationStack {
                WatchAddExerciseView(
                    model: model,
                    mode: model.addExerciseMode,
                    onExit: {
                        model.goBackToHome()
                        showingAddPicker = false
                    },
                    onAdded: {
                        model.goBackToHome()
                        showingAddPicker = false
                    })
            }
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

    /// Whole-workout muscles above the exercise rows (Cladiron Watch v4).
    private var musclesSection: some View {
        let summary = WatchWorkoutMusclesView(model: model)
        return Button {
            WatchHaptics.tap()
            showingMuscles = true
        } label: {
            WatchTitleSubtitleCard(
                title: String(localized: "Muscles ›"),
                subtitle: Self.muscleSummary(for: model),
                fill: WatchTone.accentSoft,
                titleColor: WatchTone.accent,
                subtitleColor: WatchTone.primary)
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier("watchStrength.muscles")
        .accessibilityValue(Text(summary.title))
    }

    static func muscleSummary(for model: WatchStrengthFlowModel) -> String {
        let view = WatchWorkoutMusclesView(model: model)
        let names = view.primary.prefix(3).map(\.displayName)
        return names.isEmpty ? "No exercises" : names.joined(separator: " · ")
    }

    /// The workout-wide default. Once an exercise has started it keeps its own
    /// scheme; the picker only changes the ladder for exercises not yet begun.
    private var repSchemeSection: some View {
        Button {
            WatchHaptics.tap()
            showingRepScheme = true
        } label: {
            HStack(spacing: 4) {
                Text("Rep Scheme")
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text(repSchemeTitle)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.accent)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 10)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityLabel(Text("Rep Scheme"))
        .accessibilityValue(Text(repSchemeTitle))
        .accessibilityIdentifier("watchStrength.repScheme")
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
                            Text(preset.title).watchBody()
                            Spacer(minLength: 4)
                            if preset.ladder == model.currentRepScheme {
                                Image(systemName: "checkmark")
                                    .watchCaptionBold()
                                    .foregroundStyle(WatchTone.accent)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchStrength.repScheme.\(preset.accessibilityID)")
                }
                WatchBackButton { showingRepScheme = false }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                    .accessibilityIdentifier("watchStrength.repScheme.dismiss")
            }
            .watchScreenTitle("Rep Scheme", showsBack: false)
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
            .buttonStyle(.watchTap)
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
            showingAddMenu = true
        } label: {
            WatchTitleSubtitleCard(
                title: String(localized: "Add exercise"),
                fill: WatchTone.surface,
                showsChevron: true)
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier("watchStrength.addExercise")
    }

    /// Opens the shared picker after the small Add Exercise menu has
    /// dismissed; presenting two sheets in the same turn drops the second.
    private func requestAddPicker(_ mode: WatchAddExerciseMode) {
        model.goToAddExercise(mode: mode)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(320))
            guard !Task.isCancelled, case .addExercise = model.stage else { return }
            showingAddPicker = true
        }
    }

    private var removeAlertBinding: Binding<Bool> {
        Binding(get: { exerciseToRemove != nil }, set: { if !$0 { exerciseToRemove = nil } })
    }

    private func row(_ exercise: Exercise) -> some View {
        let presentation = rowPresentations[exercise.id] ?? WatchWorkoutExerciseRowPresentation(
            exerciseName: exercise.name,
            completedSetCount: model.completedWorkingSets(for: exercise),
            plannedSetCount: model.plannedWorkingSets(for: exercise).count)
        let progressText = presentation.plannedSetCount > 0
            ? String(localized: "Set \(presentation.completedSetCount)/\(presentation.plannedSetCount)")
            : String(localized: "\(presentation.completedSetCount) sets")
        let muscle = WatchExerciseMuscleText.primary(for: exercise)
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(exercise.name.localizedExerciseName)
                    .watchBodySemibold()
                    .lineLimit(presentation.exerciseNameMaxLines, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !muscle.isEmpty {
                    Text(muscle)
                        .watchCaption()
                        .foregroundStyle(WatchTone.accent)
                }
                Text(progressText)
                    .watchCaptionSemibold()
                    .monospacedDigit()
                    .foregroundStyle(WatchTone.secondary)
                if pendingExerciseID == exercise.id { ProgressView().controlSize(.mini) }
            }
            Image(systemName: "chevron.right")
                .watchCaptionSemibold()
                .foregroundStyle(WatchTone.secondary)
        }
        .frame(minHeight: 52, alignment: .leading)
        .padding(.vertical, 2)
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .background(RoundedRectangle(cornerRadius: 16)
            .fill(isCurrent(exercise) ? WatchTone.accentSoft : WatchTone.surface))
        .overlay(RoundedRectangle(cornerRadius: 16)
            .stroke(isCurrent(exercise) ? WatchTone.accent : Color.clear, lineWidth: 2))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(presentation.exerciseName), \(muscle), \(presentation.completedSetCount) of \(presentation.plannedSetCount) sets"))
        .accessibilityAddTraits(isCurrent(exercise) ? .isSelected : [])
    }

    private func isCurrent(_ exercise: Exercise) -> Bool {
        if case .keypad(let current) = model.stage { return current.id == exercise.id }
        return false
    }
}
