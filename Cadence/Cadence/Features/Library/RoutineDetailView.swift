import SwiftUI
import SwiftData
import CadenceCore
import CadenceExerciseImages
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

struct RoutineDetailView: View {
    let plan: WorkoutPlan
    let onEditorStart: (EditablePlan) -> Void
    /// Present when the detail is opened from Find. The routine's exercise
    /// rows then expose read-only exercise information.
    let onOpenExercise: ((String) -> Void)?
    /// Present when this routine can be copied into a new custom routine.
    let onCopy: (() -> Void)?

    init(plan: WorkoutPlan,
         onEditorStart: @escaping (EditablePlan) -> Void,
         onOpenExercise: ((String) -> Void)? = nil,
         onCopy: (() -> Void)? = nil) {
        self.plan = plan
        self.onEditorStart = onEditorStart
        self.onOpenExercise = onOpenExercise
        self.onCopy = onCopy
    }

    @Environment(AppSettings.self) private var settings
    @Query(sort: \Assessment.date, order: .reverse) private var assessments: [Assessment]
    @State private var expansion = RowExpansion<Int>()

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

    private var hasPercentageItems: Bool {
        plan.items.contains { $0.loadPercentage != nil }
    }

    private var missingE1RMMovements: [String] {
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    tag(plan.schemeSummary)
                    if plan.flexibleScheme { tag(String(localized: "Flexible")) }
                }

                if !muscleGroups.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Targets").font(CadenceType.bodySemibold)
                        Text(muscleGroups.map(\.displayName).joined(separator: ", "))
                            .font(CadenceType.body).foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("routine.muscleGroups")
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 8) {
                        CadenceSectionHeader("Exercises")
                        Spacer(minLength: 0)
                        if !photoItemIDs.isEmpty {
                            ExpandAllControl(allExpanded: allExpanded,
                                             identifier: "routine.toggleAllPhotos",
                                             onToggle: toggleAll)
                        }
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(plan.items) { item in
                            ExercisePhotoExpansionRow(
                                imageName: imageName(for: item),
                                isExpanded: expansion.isExpanded(item.id),
                                accessibilityIdentifier: "routine.photo.toggle.\(item.id)",
                                onToggle: { toggle(item) }
                            ) {
                                HStack(alignment: .top, spacing: 4) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.movement).font(CadenceType.bodySemibold)
                                        let line = Format.prescription(item, ladder: nil, unit: settings.unit,
                                                                       assessedE1RM: e1RMs[item.movement])
                                        if !line.isEmpty {
                                            Text(line).font(CadenceType.body).foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    if let onOpenExercise {
                                        Button { onOpenExercise(item.movement) } label: {
                                            Image(systemName: "info.circle")
                                                .foregroundStyle(CadenceTheme.accentText)
                                                .frame(minWidth: 44, minHeight: 44)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("routine.exercise.info.\(item.id)")
                                        .accessibilityLabel("Exercise details")
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                .padding()
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))

                if !missingE1RMMovements.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle").foregroundStyle(.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Set your 1RM")
                                .font(CadenceType.bodySemibold)
                            Text("Record a 1RM test for \(missingE1RMMovements.joined(separator: ", ")) to see computed loads.")
                                .font(CadenceType.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityIdentifier("routine.missing1RM")
                }

                if let notes = plan.notes {
                    Text(notes).font(CadenceType.caption).foregroundStyle(.secondary)
                }

                if let group = WorkoutRoutineCatalog.group(forPlanID: plan.id) {
                    CoachSourcesLink(citationIds: group.info.citations.map(\.id),
                                     identifier: "routine.sources")
                }

                if let onCopy {
                    Button(action: onCopy) {
                        Label("Copy", systemImage: "doc.on.doc")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("routine.copy")
                }

                if plan.flexibleScheme {
                    NavigationLink {
                        RepSchemePicker(plan: plan, onEditorStart: onEditorStart)
                    } label: {
                        Label("Choose Scheme & Start", systemImage: "play.fill")
                            .font(CadenceType.title)
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .cadenceGlassButton(prominent: true, tint: .green)
                    .accessibilityIdentifier("routine.chooseScheme")
                } else {
                    NavigationLink {
                        WorkoutPlanEditor(
                            plan: .from(plan: plan, ladder: nil, unit: settings.unit,
                                       warmupMinutes: settings.warmupMinutes, cooldownMinutes: settings.cooldownMinutes),
                            onStart: onEditorStart)
                    } label: {
                        Label("Start", systemImage: "play.fill")
                            .font(CadenceType.title)
                            .frame(maxWidth: .infinity, minHeight: 56)
                    }
                    .cadenceGlassButton(prominent: true, tint: .green)
                    .accessibilityIdentifier("routine.start")
                }
            }
            .padding()
        }
        .navigationTitle(plan.name)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("routine.detail")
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

    private func toggle(_ item: PlanItem) {
        withAnimation(.easeInOut(duration: 0.18)) {
            expansion.toggle(item.id)
        }
    }

    private func toggleAll() {
        withAnimation(.easeInOut(duration: 0.18)) {
            if allExpanded {
                expansion.collapseAll()
            } else {
                expansion.expandAll(photoItemIDs)
            }
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .font(CadenceType.captionMedium)
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(.tint.opacity(0.15), in: Capsule())
            .foregroundStyle(CadenceTheme.accentText)
    }
}
