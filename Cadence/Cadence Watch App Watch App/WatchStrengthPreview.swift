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

    init(launch: WatchLiftLaunch, citationIDs: [String] = []) {
        self.launch = launch
        self.citationIDs = citationIDs
        _setup = State(initialValue: WatchStrengthPreviewSetup(launch: launch))
        _exerciseNames = State(initialValue: launch.exerciseNames)
    }

    private var launchPartners: [String] { launch.planPayload?.strength?.performers?.filter { !$0.isOwner }.map(\.displayName) ?? [] }
    private var displayedReps: [Int] { setup.repOverride ?? WatchStrengthPreviewDefaults.fallbackReps }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                NavigationLink { repDefaults } label: {
                    WatchConceptRow(title: "Rep default", fill: WatchTone.surface, showsChevron: false,
                                    trailingText: WatchStrengthPreviewDefaults.repsText(displayedReps),
                                    trailingColor: WatchTone.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.repDefaults")
                .accessibilityValue(WatchStrengthPreviewDefaults.repsText(displayedReps))

                NavigationLink { partnerPicker } label: {
                    WatchConceptRow(title: "Partners", fill: WatchTone.accentSoft, showsChevron: false,
                                    trailingText: WatchStrengthPreviewDefaults.partnersValueText(setup.normalizedPartnerNames) + " ›",
                                    trailingColor: WatchTone.accent)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.preview.partners")
                .accessibilityValue(WatchStrengthPreviewDefaults.partnersText(setup.normalizedPartnerNames))

                NavigationLink { restPicker } label: {
                    WatchConceptRow(title: "Rest", fill: WatchTone.surface, showsChevron: false,
                                    trailingText: WatchStrengthPreviewDefaults.restText(setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds),
                                    trailingColor: WatchTone.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.preview.rest")
                .accessibilityValue(WatchStrengthPreviewDefaults.restText(setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds))

                if let why = WatchLiftWhyPresentation(rationale: launch.rationale) {
                    NavigationLink {
                        WatchLiftWhyView(presentation: why, citationIDs: citationIDs)
                    } label: {
                        WatchConceptRow(title: LocalizedStringKey(why.title), icon: "questionmark.circle",
                                        fill: WatchTone.surface, showsChevron: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watchStrength.whyThisWorkout")
                }
                if !citationIDs.isEmpty {
                    WatchCoachLineView(line: WatchCoachLine(text: "Workout sources", citationIDs: citationIDs))
                }

                HStack {
                    Text("Exercises")
                        .font(WatchType.captionSemibold)
                        .foregroundStyle(WatchTone.secondary)
                    Spacer()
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
                }
                .padding(.top, 2)

                if exerciseNames.isEmpty {
                    Text("No exercises yet. Add one with Add exercise, or start and add during the workout.")
                        .font(WatchType.body)
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(exerciseNames, id: \.self) { name in
                    HStack(spacing: 4) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name.localizedExerciseName)
                                .font(WatchType.bodySemibold)
                                .fixedSize(horizontal: false, vertical: true)
                            setLines(for: name)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        NavigationLink {
                            WatchSuggestedExerciseInfoView(name: name)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(WatchType.captionSemibold)
                                .foregroundStyle(WatchTone.secondary)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(name) details")
                    }
                    .frame(minHeight: 48)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 0.6) {
                        WatchHaptics.tap()
                        exerciseAction = name
                    }
                    .accessibilityAction(named: Text("Delete Exercise")) {
                        removeExercise(named: name)
                    }
                    .accessibilityAction(named: Text("Swap Exercise")) {
                        swapTarget = WatchExerciseSwapTarget(name: name)
                    }
                }
                NavigationLink {
                    WatchPreviewAddExerciseView(
                        existingNames: $exerciseNames,
                        addedPrescriptions: $addedPrescriptions)
                } label: {
                    WatchConceptRow(title: "Add exercise", icon: "plus", fill: WatchTone.accentSoft,
                                    showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchStrength.preview.addExercise")

                if manager.isActive {
                    Text("Finish or resume your current workout first.")
                        .font(WatchType.body)
                }
                WatchPrimaryStartButton {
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
        .navigationTitle("Strength")
        .onAppear(perform: applyStoredDefaults)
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
        exerciseNames.removeAll { $0.caseInsensitiveCompare(name) == .orderedSame }
        addedPrescriptions = addedPrescriptions.filter { $0.key.caseInsensitiveCompare(name) != .orderedSame }
        exerciseAction = nil
    }

    private func swapExercise(named name: String, to replacement: String) -> WatchExerciseAddResult {
        let trimmed = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = exerciseNames.firstIndex(where: { $0.caseInsensitiveCompare(name) == .orderedSame })
        else { return .unavailable(name: trimmed) }
        let duplicate = exerciseNames.enumerated().contains { offset, existing in
            offset != index && existing.caseInsensitiveCompare(trimmed) == .orderedSame
        }
        guard !duplicate else { return .alreadyPresent(name: trimmed) }
        let oldPrescription = addedPrescriptions[name]
            ?? launch.planPayload?.strength?.prescriptions.first(where: {
                $0.exerciseName.caseInsensitiveCompare(name) == .orderedSame
            })
        exerciseNames[index] = trimmed
        addedPrescriptions.removeValue(forKey: name)
        if var oldPrescription {
            oldPrescription.exerciseName = trimmed
            addedPrescriptions[trimmed] = oldPrescription
        }
        swapTarget = nil
        WatchHaptics.success()
        AccessibilityNotification.Announcement("Swapped to \(trimmed)").post()
        return .added(name: trimmed)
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

    private var repDefaults: some View {
        WatchPreviewRepPicker(reps: Binding(get: { setup.repOverride ?? WatchStrengthPreviewDefaults.fallbackReps },
                                            set: { setup.repOverride = $0 }))
    }

    private var partnerPicker: some View { WatchPreviewPartnerPicker(setup: $setup) }

    private var restPicker: some View {
        WatchPreviewRestPicker(seconds: Binding(get: { setup.restSeconds ?? WatchStrengthPreviewDefaults.fallbackRestSeconds },
                                                set: { setup.restSeconds = $0 }))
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
