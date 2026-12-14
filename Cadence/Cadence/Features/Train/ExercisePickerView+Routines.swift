import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// The sheet payload for the routine editor. A copy carries the source plan by
/// value, so the editor cannot mutate the routine it was opened from.
enum RoutineEditorPresentation: Identifiable {
    case new
    case copy(WorkoutPlan)
    case edit(routineID: UUID, plan: WorkoutPlan)

    var id: String {
        switch self {
        case .new: return "new"
        case .copy(let plan): return "copy-\(plan.id)"
        case .edit(let routineID, _): return "edit-\(routineID.uuidString)"
        }
    }

    var mode: CustomRoutineEditorView.Mode {
        switch self {
        case .new: return .new
        case .copy(let plan): return .copy(plan)
        case .edit(let routineID, let plan): return .edit(routineID: routineID, plan: plan)
        }
    }
}

extension ExercisePickerView {
    /// Find's four top-level content pills. They stay in one horizontally
    /// scrolling row so the longer Yoga labels never wrap or crowd the list.
    @ViewBuilder
    var findContentPills: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(FindContentKind.allCases, id: \.self) { kind in
                        CadenceFilterPill(title: kind.title,
                                          isSelected: findContent == kind,
                                          compact: true) {
                            findContent = kind
                        }
                        .accessibilityIdentifier(kind.accessibilityIdentifier)
                    }
                }
                .padding(.vertical, 2)
            }
            .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 16))
            .listRowBackground(Color.clear)
        }
    }

    var findSearchPrompt: String {
        switch findContent {
        case .exercises: return String(localized: "Search name, muscle, or equipment")
        case .strengthRoutines: return String(localized: "Search routines")
        case .poses: return String(localized: "Search asanas")
        case .yogaRoutines: return String(localized: "Search yoga routines")
        }
    }
}

extension ExercisePickerView.FindContentKind {
    var title: String {
        switch self {
        case .exercises: return String(localized: "Exercises")
        case .strengthRoutines: return String(localized: "Strength Routines")
        case .poses: return String(localized: "Poses")
        case .yogaRoutines: return String(localized: "Yoga Routines")
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .exercises: return "find.content.exercises"
        case .strengthRoutines: return "find.content.strengthRoutines"
        case .poses: return "find.content.poses"
        case .yogaRoutines: return "find.content.yogaRoutines"
        }
    }
}

extension ExercisePickerView {
    @ViewBuilder
    var routinesListContent: some View {
        Section {
            Button {
                routineEditor = .new
            } label: {
                Label("New Strength Routine", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("find.routine.new")
        }

        if !filteredCustomRoutines.isEmpty {
            Section("My Routines") {
                ForEach(filteredCustomRoutines) { routine in
                    NavigationLink(value: ExercisePickerView.ExerciseDetailRoute.customRoutine(routine.id)) {
                        RoutineBrowserRow(name: routine.name,
                                          exerciseCount: routine.exerciseCount,
                                          isCustom: true)
                    }
                    .accessibilityIdentifier("find.customRoutine.\(routine.id.uuidString)")
                }
            }
        }

        if filteredRoutineGroups.isEmpty {
            Section {
                ContentUnavailableView.search(text: query)
            }
        } else {
            ForEach(filteredRoutineGroups) { group in
                Section {
                    ForEach(group.plans) { plan in
                        NavigationLink(value: ExercisePickerView.ExerciseDetailRoute.routine(plan.id)) {
                            RoutineBrowserRow(name: plan.name,
                                              exerciseCount: plan.items.count,
                                              isCustom: false)
                        }
                        .accessibilityIdentifier("find.routine.\(plan.id)")
                    }
                    CoachSourcesLink(citationIds: group.info.citations.map(\.id),
                                     identifier: "find.routine.sources.\(group.id)")
                } header: {
                    Text(LocalizedStringKey(group.info.groupName))
                }
            }
        }
    }

    /// Built-in routines filtered by routine name or an exercise name. The
    /// group keeps its evidence citations when only some of its plans match.
    var filteredRoutineGroups: [WorkoutRoutineGroup] {
        RoutineBrowserFilter.groups(WorkoutRoutineCatalog.all, matching: query)
    }

    var filteredCustomRoutines: [CustomRoutine] {
        let ids = Set(RoutineBrowserFilter.names(customRoutines.map(\.name),
                                                matching: query))
        return customRoutines.filter { ids.contains($0.name) }
    }

    /// Opens an exercise from a routine as read-only information. The Find
    /// exercise route is intentionally not reused here: routine rows are
    /// informational and must not add work by accident.
    func openRoutineExercise(named movement: String) {
        path.append(ExercisePickerView.ExerciseDetailRoute.exerciseInfo(movement))
    }

    /// Hands the finished plan to Today's start flow. Routines are the sole
    /// planning route now that the persistent workout draft is gone.
    func startRoutinePlan(_ plan: EditablePlan) {
        rootTabSelection.wrappedValue = .home
        path.removeAll()
        Task { @MainActor in
            await Task.yield()
            NotificationCenter.default.post(name: .cadenceStartRoutinePlan, object: plan)
        }
    }

    /// Copy always opens the editor; nothing is written until the user saves.
    func copyRoutine(_ plan: WorkoutPlan) {
        routineEditor = .copy(plan)
    }
}

/// One routine row in Find. NavigationLink supplies the disclosure chevron.
struct RoutineBrowserRow: View {
    let name: String
    let exerciseCount: Int
    let isCustom: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(name)
                    .font(CadenceType.bodySemibold)
                if isCustom {
                    Text("Custom")
                        .font(CadenceType.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Text("\(exerciseCount) exercises")
                .font(CadenceType.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: CGFloat(LayoutMetrics.listRowMinHeight))
    }
}
