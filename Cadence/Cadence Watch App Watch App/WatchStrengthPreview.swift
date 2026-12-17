import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Shared setup for Strength plans (Coach's Pick, Routines, Previous); values
/// shown here are exactly what Start uses.
struct WatchStrengthPreview: View {
    let launch: WatchLiftLaunch
    var citationIDs: [String] = []
    @Environment(AppSettings.self) var settings
    @Environment(WatchWorkoutManager.self) private var manager
    @Environment(\.modelContext) private var context
    @AppStorage(WatchStrengthPreviewDefaults.repPatternKey) private var lastRepPattern = "8-8-8"
    @AppStorage(WatchStrengthPreviewDefaults.partnersKey) private var lastPartners = ""
    @AppStorage(WatchStrengthPreviewDefaults.restSecondsKey) private var lastRestSeconds = 60
    @AppStorage(WatchStrengthPreviewDefaults.partnersChosenKey) private var partnersChosen = false
    @AppStorage(WatchStrengthPreviewDefaults.startingLifterKey) private var lastStartingLifter = ""
    @State var setup: WatchStrengthPreviewSetup
    @State private var exerciseNames: [String]
    @State private var addedPrescriptions: [String: PlannedExercisePrescription] = [:]
    @State private var appliedDefaults = false
    @State private var startedLaunch: WatchLiftLaunch?
    @State private var startedPartners: [String] = []
    @State private var startedStartingLifter: String?
    @State private var startedRest: Int?
    @State private var exerciseAction: String?
    @State private var swapTarget: WatchExerciseSwapTarget?
    @State private var infoExercise: String?
    @State private var longPressHandled = false
    @State private var exerciseDetails: [String: Exercise] = [:]

    init(launch: WatchLiftLaunch, citationIDs: [String] = []) {
        self.launch = launch
        self.citationIDs = citationIDs
        _setup = State(initialValue: WatchStrengthPreviewSetup(launch: launch))
        _exerciseNames = State(initialValue: launch.exerciseNames)
    }

    private var launchPartners: [String] { launch.planPayload?.strength?.performers?.filter { !$0.isOwner }.map(\.displayName) ?? [] }
    private var displayedReps: [Int] { setup.repOverride ?? WatchStrengthPreviewDefaults.fallbackReps }

    private var navigationTitleText: String {
        launch.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Strength" : launch.title
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                NavigationLink { repDefaults } label: {
                    WatchTitleSubtitleCard(
                        title: "Rep scheme",
                        subtitle: WatchStrengthPreviewDefaults.repsText(displayedReps))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.repDefaults")
                .accessibilityValue(WatchStrengthPreviewDefaults.repsText(displayedReps))

                NavigationLink { partnerPicker } label: {
                    WatchTitleSubtitleCard(
                        title: "Partners",
                        subtitle: WatchStrengthPreviewDefaults.partnersValueText(setup.normalizedPartnerNames))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.preview.partners")
                .accessibilityValue(WatchStrengthPreviewDefaults.partnersText(setup.normalizedPartnerNames))

                NavigationLink { restPicker } label: {
                    WatchTitleSubtitleCard(
                        title: "Rest",
                        subtitle: WatchStrengthPreviewDefaults.restText(setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.preview.rest")
                .accessibilityValue(WatchStrengthPreviewDefaults.restText(setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds))

                if let why = WatchLiftWhyPresentation(rationale: launch.rationale) {
                    NavigationLink {
                        WatchLiftWhyView(presentation: why, citationIDs: citationIDs)
                    } label: {
                        WatchTitleSubtitleCard(title: why.title,
                                               subtitle: why.whyWorkout,
                                               showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchStrength.whyThisWorkout")
                }
                if !citationIDs.isEmpty {
                    WatchCoachLineView(line: WatchCoachLine(text: "Workout sources", citationIDs: citationIDs))
                }

                if exerciseNames.isEmpty {
                    Text("No exercises yet. Add one with Add exercise, or start and add during the workout.")
                        .font(WatchType.body)
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(exerciseNames, id: \.self) { name in
                    exerciseRow(name)
                }
                NavigationLink {
                    WatchPreviewAddExerciseView(
                        existingNames: $exerciseNames,
                        addedPrescriptions: $addedPrescriptions)
                } label: {
                    WatchTitleSubtitleCard(
                        title: "Add exercise",
                        icon: "plus",
                        iconColor: WatchTone.primary,
                        fill: WatchTone.surface,
                        showsChevron: false)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.preview.addExercise")

                if !exerciseNames.isEmpty {
                    Button("Clear") {
                        WatchHaptics.tap()
                        exerciseNames = []
                        addedPrescriptions = [:]
                    }
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("watchStrength.preview.clearExercises")
                }

                if manager.isActive {
                    Text("Finish or resume your current workout first.")
                        .font(WatchType.body)
                }
                WatchPrimaryStartButton(title: "Start Strength") {
                    rememberDefaults()
                    startedPartners = setup.normalizedPartnerNames
                    startedStartingLifter = setup.normalizedStartingLifterName
                    startedRest = setup.restSeconds
                    startedLaunch = preparedLaunch()
                }
                .disabled(manager.isActive)
                .accessibilityIdentifier("watchStrength.preview.start")
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(navigationTitleText)
        .onAppear(perform: applyStoredDefaults)
        .task(id: exerciseNames.joined(separator: "|")) {
            loadExerciseDetails()
        }
        .confirmationDialog(
            "Exercise options",
            isPresented: Binding(get: { exerciseAction != nil },
                                 set: { if !$0 { exerciseAction = nil } }),
            titleVisibility: .visible,
            presenting: exerciseAction
        ) { name in
            Button("Swap Exercise") {
                swapTarget = WatchExerciseSwapTarget(name: name)
                exerciseAction = nil
            }
            Button("Delete Exercise", role: .destructive) {
                removeExercise(named: name)
                exerciseAction = nil
            }
            .accessibilityHint(Text("This removes the exercise from this Strength plan."))
            Button("Cancel", role: .cancel) { exerciseAction = nil }
        } message: { name in
            Text(name)
        }
        .sheet(item: $swapTarget) { target in
            NavigationStack {
                WatchPreviewSwapExerciseView(
                    targetName: target.name,
                    existingNames: exerciseNames.filter {
                        $0.caseInsensitiveCompare(target.name) != .orderedSame
                    },
                    onSwap: { replacement in
                        swapExercise(named: target.name, to: replacement)
                    },
                    onBack: { swapTarget = nil })
            }
        }
        .navigationDestination(isPresented: infoDestinationBinding) {
            if let infoExercise {
                WatchSuggestedExerciseInfoView(name: infoExercise)
            }
        }
        .navigationDestination(isPresented: Binding(get: { startedLaunch != nil },
            set: { if !$0 { startedLaunch = nil } })) {
                if let started = startedLaunch {
                    WatchStrengthView(title: started.title, plannedExerciseNames: started.exerciseNames,
                        repLadder: started.repLadder, planPayload: started.planPayload,
                        initialPartnerNames: startedPartners,
                        startingPerformerName: startedStartingLifter,
                        restSeconds: startedRest)
                }
            }
    }

    private var infoDestinationBinding: Binding<Bool> {
        Binding(get: { infoExercise != nil },
                set: { if !$0 { infoExercise = nil } })
    }

    private func loadExerciseDetails() {
        var next: [String: Exercise] = [:]
        for name in exerciseNames {
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
            descriptor.fetchLimit = 1
            if let exercise = (try? context.fetch(descriptor))?.first {
                next[name] = exercise
            } else if let cached = exerciseDetails[name] {
                next[name] = cached
            }
        }
        exerciseDetails = next
    }

    private func exerciseRow(_ name: String) -> some View {
        let detail = exerciseDetails[name]
        return Button {
            if longPressHandled {
                longPressHandled = false
                return
            }
            WatchHaptics.tap()
            infoExercise = name
        } label: {
            HStack(spacing: 8) {
                WatchExerciseThumbnail(imageName: detail?.imageName, size: 42)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name.localizedExerciseName)
                        .font(WatchType.bodySemibold)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail {
                        Text(WatchExerciseMuscleText.primary(for: detail))
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.accent)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let count = setCount(for: name) {
                    Text(count == 1 ? "1 set" : "\(count) sets")
                        .font(WatchType.captionSemibold)
                        .foregroundStyle(WatchTone.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
            }
            .frame(minHeight: 52)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.6).onEnded { _ in
            WatchHaptics.tap()
            longPressHandled = true
            exerciseAction = name
            // If no tap follows the long-press, don't swallow the next real tap.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { longPressHandled = false }
        })
        .accessibilityLabel(Text(name.localizedExerciseName))
        .accessibilityHint(Text("Opens exercise info. Long press to delete or swap."))
        .accessibilityAction(named: Text("Delete Exercise")) {
            removeExercise(named: name)
        }
        .accessibilityAction(named: Text("Swap Exercise")) {
            swapTarget = WatchExerciseSwapTarget(name: name)
        }
    }

    private func setCount(for name: String) -> Int? {
        let prepared = setup.preparedLaunch(from: launch)
        if let prescription = prepared.planPayload?.strength?.prescriptions.first(where: {
            $0.exerciseName.caseInsensitiveCompare(name) == .orderedSame
        }) {
            return prescription.sets.count
        }
        return prepared.repLadder.isEmpty ? nil : prepared.repLadder.count
    }

    private func applyStoredDefaults() {
        guard !appliedDefaults else { return }
        appliedDefaults = true
        setup.repOverride = WatchStrengthPreviewDefaults.repPattern(stored: lastRepPattern)
        setup.restSeconds = WatchStrengthPreviewDefaults.restSeconds(stored: lastRestSeconds)
        setup.partnerNames = WatchStrengthPreviewDefaults.partnerNames(stored: lastPartners,
            launchPartners: launchPartners, previouslyChosen: partnersChosen)
        setup.startingLifterName = WatchStrengthPreviewDefaults.startingLifter(
            stored: lastStartingLifter, partnerNames: setup.normalizedPartnerNames)
    }

    private func removeExercise(named name: String) {
        WatchHaptics.delete()
        let result = WatchStrengthPreviewExerciseEdits.removing(
            name, from: exerciseNames, addedPrescriptions: addedPrescriptions)
        exerciseNames = result.exerciseNames
        addedPrescriptions = result.addedPrescriptions
        exerciseAction = nil
    }

    private func swapExercise(named name: String, to replacement: String) -> WatchExerciseAddResult {
        let result = WatchStrengthPreviewExerciseEdits.swapping(
            name, with: replacement, launch: launch,
            names: exerciseNames, addedPrescriptions: addedPrescriptions)
        guard result.didChange else {
            let trimmed = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return .unavailable(name: trimmed) }
            if exerciseNames.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
                return .alreadyPresent(name: trimmed)
            }
            return .unavailable(name: trimmed)
        }
        WatchHaptics.success()
        exerciseNames = result.exerciseNames
        addedPrescriptions = result.addedPrescriptions
        swapTarget = nil
        AccessibilityNotification.Announcement("Swapped to \(replacement)").post()
        return .added(name: replacement)
    }

    private func rememberDefaults() {
        lastRepPattern = WatchStrengthPreviewDefaults.repsText(displayedReps)
        lastRestSeconds = setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds
        lastPartners = WatchCustomStrengthDefaults.encodedPartners(setup.normalizedPartnerNames)
        lastStartingLifter = setup.normalizedStartingLifterName ?? ""
        partnersChosen = true
    }

    /// Applies the review choices to the launch value and keeps the visible
    /// exercise list authoritative after Clear/Add exercise edits.
    private func preparedLaunch() -> WatchLiftLaunch {
        var prepared = setup.preparedLaunch(from: launch)
        prepared.exerciseNames = exerciseNames
        var payload = prepared.planPayload ?? WatchPlanPayload(title: prepared.title)
        var strength = payload.strength ?? .init(exerciseNames: exerciseNames)
        let existing = strength.prescriptions
        strength.exerciseNames = exerciseNames
        strength.prescriptions = exerciseNames.map { name in
            addedPrescriptions[name]
                ?? existing.first { $0.exerciseName.caseInsensitiveCompare(name) == .orderedSame }
                ?? PlannedExercisePrescription(exerciseName: name,
                    sets: prepared.repLadder.map { PlannedSetPrescription(targetReps: $0) })
        }
        payload.strength = strength
        prepared.planPayload = payload
        return prepared
    }

}

/// Pre-start Add Exercise; reuses the search-first picker and appends on tap.
struct WatchPreviewAddExerciseView: View {
    @Binding var existingNames: [String]
    @Binding var addedPrescriptions: [String: PlannedExercisePrescription]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    var body: some View {
        WatchAddExercisePicker(
            existingNames: existingNames,
            activeWorkingSets: [],
            onAddCatalog: { entry in
                add(name: entry.name)
            },
            onAddSuggested: { exercise, entry in
                let result = add(name: entry.name)
                if case .added = result {
                    addedPrescriptions[entry.name] = PlannedExercisePrescription(
                        exerciseName: entry.name,
                        sets: (0..<max(1, exercise.plannedSets)).map { _ in
                            PlannedSetPrescription(targetReps: exercise.repRange.lowerBound)
                        })
                }
                return result
            },
            onCreateCustom: { name, attribution in
                addCustom(name: name, attribution: attribution)
            },
            onBack: { dismiss() },
            onAdded: { dismiss() })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchTone.canvas.ignoresSafeArea())
    }

    private func add(name: String) -> WatchExerciseAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .unavailable(name: trimmed) }
        guard !existingNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame })
        else { return .alreadyPresent(name: trimmed) }
        existingNames.append(trimmed)
        return .added(name: trimmed)
    }

    private func addCustom(name: String,
                           attribution: WatchCustomExerciseMuscleAttribution) -> WatchExerciseAddResult {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, attribution.hasPrimaryMuscle,
              let exercise = try? context.findOrCreateExercise(named: trimmed,
                category: WatchCustomExerciseDefinition.category(for: attribution.primary),
                primaryMuscles: attribution.primaryIDs,
                secondaryMuscles: attribution.secondaryIDs) else { return .unavailable(name: trimmed) }
        guard !existingNames.contains(where: { $0.caseInsensitiveCompare(exercise.name) == .orderedSame })
        else { return .alreadyPresent(name: exercise.name) }
        existingNames.append(exercise.name)
        return .added(name: exercise.name)
    }
}
