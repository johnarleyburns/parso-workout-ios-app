import SwiftUI
import SwiftData
import CadenceCore
import CadenceExerciseImages
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

private struct ExerciseInfoTarget: Identifiable {
    let id = UUID()
    let movement: String
}

/// The full routine page. Built-in routines are read-only; a custom routine
/// supplies `onEdit` so the owner can change the plan they authored. Exercise
/// photos and details expand in place, and Start stays pinned to the bottom.
struct RoutineDetailView: View {
    let plan: WorkoutPlan
    let onStart: ((WorkoutPlan, [Int]?) -> Void)?
    /// Present when the detail is opened from Find. The routine's exercise
    /// rows then expose read-only exercise information.
    let onOpenExercise: ((String) -> Void)?
    /// Present only for a saved custom routine. Built-ins never pass this.
    let onEdit: (() -> Void)?
    /// Present when this routine can be copied into a new custom routine.
    let onCopy: (() -> Void)?
    /// Calendar schedule flow: forced Schedule checkbox, no Start bar.
    let scheduleOnly: Bool
    let initialScheduleDate: Date
    let onScheduled: (() -> Void)?

    init(plan: WorkoutPlan,
         onStart: ((WorkoutPlan, [Int]?) -> Void)? = nil,
         onOpenExercise: ((String) -> Void)? = nil,
         onEdit: (() -> Void)? = nil,
         onCopy: (() -> Void)? = nil,
         scheduleOnly: Bool = false,
         initialScheduleDate: Date = Date(),
         onScheduled: (() -> Void)? = nil) {
        self.plan = plan
        self.onStart = onStart
        self.onOpenExercise = onOpenExercise
        self.onEdit = onEdit
        self.onCopy = onCopy
        self.scheduleOnly = scheduleOnly
        self.initialScheduleDate = initialScheduleDate
        self.onScheduled = onScheduled
    }

    @Environment(AppSettings.self) private var settings
    @Query(sort: \Assessment.date, order: .reverse) private var assessments: [Assessment]
    @Query(filter: #Predicate<Exercise> { $0.isCustom == true },
           sort: \Exercise.name) var customExercises: [Exercise]
    @State private var expansion = RowExpansion<Int>()
    @State var descriptionExpanded = false
    @State private var exerciseInfoMovement: ExerciseInfoTarget?

    private var e1RMs: [String: Double] {
        let summaries = AssessmentMath.summaries(from: assessments)
        var result: [String: Double] = [:]
        for s in summaries where s.kind == .e1RM {
            if let name = s.exerciseName, !name.isEmpty {
                result[name] = max(result[name] ?? 0, s.latest)
            }
        }
        return result
    }

    var missingE1RMMovements: [String] {
        plan.items.compactMap { item -> String? in
            guard item.loadPercentage != nil else { return nil }
            return e1RMs[item.movement] == nil ? item.movement : nil
        }
    }

    private var muscleGroups: [MuscleGroup] {
        var parts = Set<MuscleGroup>()
        for name in plan.movementNames {
            if let t = ExerciseLibrary.byName[name.lowercased()] {
                parts.formUnion(ExerciseLibrary.muscleGroups(of: t))
            }
        }
        return MuscleGroup.sorted(parts)
    }

    var routineDescription: String? {
        if let group = WorkoutRoutineCatalog.group(forPlanID: plan.id) {
            let summary = group.info.displaySummary
            if !summary.isEmpty { return summary }
        }
        guard let notes = plan.notes?.trimmingCharacters(in: .whitespacesAndNewlines),
              !notes.isEmpty else { return nil }
        return notes
    }

    var canExpandDescription: Bool {
        (routineDescription?.count ?? 0) > 120
    }

    var body: some View {
        CadenceAdaptivePage { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: CadenceTheme.sectionSpacing) {
                    descriptionSection
                    prescriptionHeader
                    if !muscleGroups.isEmpty {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            CadenceSectionHeader("Targets")
                            Text(muscleGroups.map(\.displayName).joined(separator: ", "))
                                .cadenceFont(.body)
                                .foregroundStyle(CadenceTheme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityIdentifier("routine.muscleGroups")
                    }
                    routineCoverageSection
                    exercisesSection
                    if !missingE1RMMovements.isEmpty {
                        missingE1RMNotice
                    }
                    if let group = WorkoutRoutineCatalog.group(forPlanID: plan.id) {
                        CoachSourcesLink(citationIds: group.info.citations.map(\.id),
                                         identifier: "routine.sources")
                    }
                    if let onCopy {
                        Button(action: onCopy) {
                            Label("Copy", systemImage: "doc.on.doc")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CadenceSecondaryButtonStyle())
                        .accessibilityIdentifier("routine.copy")
                    }
                    scheduleSection
                }
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, CadenceTheme.pageTopInset)
                .padding(.bottom, CadenceTheme.pageBottomInset)
            }
        }
        .navigationTitle(plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let onEdit {
                ToolbarItem(placement: .topBarTrailing) {
                    CadenceToolbarIconButton(systemImage: "pencil", label: "Edit") { onEdit() }
                        .accessibilityIdentifier("routine.edit")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !scheduleOnly, let onStart {
                startBar(onStart)
            }
        }
        .accessibilityIdentifier("routine.detail")
        .sheet(item: $exerciseInfoMovement) { target in
            RoutineExerciseInfoSheet(movement: target.movement)
        }
    }

    private var prescriptionHeader: some View {
        CadenceFlowLayout(spacing: CadenceTheme.chipGap) {
            tag(plan.schemeSummary)
            if let reps = plan.repLadder, !reps.isEmpty {
                tag(reps.map(String.init).joined(separator: "-"))
            } else if plan.flexibleScheme {
                tag(String(localized: "Flexible"))
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var editableSchedulePlan: EditablePlan {
        EditablePlan.from(plan: plan, ladder: plan.repLadder, unit: settings.unit,
                          warmupMinutes: settings.warmupMinutes,
                          cooldownMinutes: settings.cooldownMinutes)
    }

    private var scheduleEstimate: Int? {
        WorkoutDurationEstimator.estimate(
            plan: editableSchedulePlan, workSecondsSamples: [])?.minutes
    }

    private var scheduleDefaultMinutes: Int {
        ScheduledWorkoutDefaults.minutes(estimate: scheduleEstimate)
    }

    private var scheduleRoutineID: UUID? {
        guard plan.id.hasPrefix(CustomRoutineFactory.planIDPrefix) else { return nil }
        let raw = String(plan.id.dropFirst(CustomRoutineFactory.planIDPrefix.count))
        return UUID(uuidString: raw)
    }

    @ViewBuilder
    private var scheduleSection: some View {
        if let data = try? ScheduledWorkoutStore.encode(
            editableSchedulePlan, customRoutineID: scheduleRoutineID) {
            ScheduleWorkoutSection(
                title: plan.name,
                payloadData: data,
                payloadVersion: ScheduledWorkoutStore.currentPayloadVersion,
                defaultDurationMinutes: scheduleDefaultMinutes,
                hasDurationEstimate: scheduleEstimate != nil,
                initialDate: scheduleOnly ? initialScheduleDate : nil,
                forcedOn: scheduleOnly,
                onSaved: scheduleOnly ? { onScheduled?() } : nil)
        }
    }

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
            HStack(alignment: .center, spacing: 8) {
                CadenceSectionHeader("Exercises")
                Spacer(minLength: 0)
                if !photoItemIDs.isEmpty {
                    ExpandAllControl(allExpanded: allExpanded,
                                     identifier: "routine.toggleAllPhotos",
                                     onToggle: toggleAll)
                }
            }
            VStack(alignment: .leading, spacing: CadenceTheme.cardSpacing) {
                ForEach(plan.items) { item in
                    ExercisePhotoExpansionRow(
                        imageName: imageName(for: item),
                        exerciseID: customExercise(for: item.movement)?.id,
                        customPhotoCount: customExercise(for: item.movement)?.customPhotoData.count ?? 0,
                        muscleRoles: muscleRoles(for: item.movement),
                        isExpanded: expansion.isExpanded(item.id),
                        accessibilityIdentifier: "routine.photo.toggle.\(item.id)",
                        onToggle: { toggle(item) }
                    ) {
                        VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                            HStack(alignment: .top, spacing: 4) {
                                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                                    Text(item.movement)
                                        .cadenceFont(.bodySemibold)
                                        .foregroundStyle(CadenceTheme.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    let line = prescriptionLine(for: item)
                                    if !line.isEmpty {
                                        Text(line)
                                            .cadenceFont(.body)
                                            .foregroundStyle(CadenceTheme.textSecondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Button { openExerciseInfo(item.movement) } label: {
                                    Image(systemName: "info.circle")
                                        .foregroundStyle(CadenceTheme.accentText)
                                        .frame(width: CadenceTheme.hitTarget,
                                               height: CadenceTheme.hitTarget)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("routine.exercise.info.\(item.id)")
                                .accessibilityLabel("Exercise details")
                            }
                            if let note = item.note?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !note.isEmpty {
                                Text(note)
                                    .cadenceFont(.caption)
                                    .foregroundStyle(CadenceTheme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .accessibilityIdentifier("routine.exercise.note.\(item.id)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .cadenceCard(inset: 12)
                }
            }
        }
    }

    @ViewBuilder
    private func startBar(_ onStart: @escaping (WorkoutPlan, [Int]?) -> Void) -> some View {
        CadenceBottomBar {
            if plan.flexibleScheme, plan.repLadder == nil {
                NavigationLink {
                    RepSchemePicker(plan: plan, onStart: onStart)
                } label: {
                    Label("Choose Scheme & Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("routine.chooseScheme")
            } else {
                Button {
                    onStart(plan, plan.repLadder)
                } label: {
                    Label("Start", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(CadencePrimaryButtonStyle())
                .accessibilityIdentifier("routine.start")
            }
        }
    }

    private var photoItemIDs: [Int] {
        plan.items.compactMap { item in
            guard let name = imageName(for: item),
                  ExerciseImageCatalog.hasImages(forImageName: name) else { return nil }
            return item.id
        }
    }

    private var allExpanded: Bool {
        expansion.isAllExpanded(photoItemIDs)
    }

    private func imageName(for item: PlanItem) -> String? {
        ExerciseLibrary.byName[item.movement.lowercased()]?.imageName
    }

    /// Find uses its own navigation route for exercise info; every other
    /// routine surface presents the same read-only detail in a sheet.
    private func openExerciseInfo(_ movement: String) {
        if let onOpenExercise {
            onOpenExercise(movement)
        } else {
            exerciseInfoMovement = ExerciseInfoTarget(movement: movement)
        }
    }

    /// Sets and reps together. The prescription already carries reps, distance,
    /// and load; only the set count is added here so the row answers "how much
    /// work" without duplicating the movement's own prescription.
    private func prescriptionLine(for item: PlanItem) -> String {
        let prescription = Format.prescription(item, ladder: nil, unit: settings.unit,
                                               assessedE1RM: e1RMs[item.movement])
        guard let sets = item.targetSets, sets > 0 else { return prescription }
        let setsText = String(localized: "\(sets) sets")
        return prescription.isEmpty ? setsText : "\(setsText) · \(prescription)"
    }

    private func toggle(_ item: PlanItem) {
        withAnimation(.easeInOut(duration: 0.16)) {
            expansion.toggle(item.id)
        }
    }

    private func toggleAll() {
        withAnimation(.easeInOut(duration: 0.16)) {
            if allExpanded {
                expansion.collapseAll()
            } else {
                expansion.expandAll(photoItemIDs)
            }
        }
    }


}
