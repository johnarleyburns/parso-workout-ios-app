import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension ExercisePickerView {
    /// The single planning-mode selection path: rows, detail, best match and
    /// custom creation all land here. Deliberately never dismisses.
    func addToPlanningDraft(_ exercise: Exercise) {
        do {
            let draft = try planningDrafts.add(exercise, to: nil, in: context)
            Haptics.selection()
            refreshDraftState(draft)
        } catch {
            planningDraftError = error.localizedDescription
        }
    }

    func refreshDraftState(_ known: PlanningDraft? = nil) {
        do {
            guard let draft = try known ?? planningDrafts.currentDraft(in: context) else {
                draftNames = []; draftSummary = nil
                return
            }
            let names = try planningDrafts.exerciseNames(for: draft)
            draftNames = Set(names.map { $0.lowercased() })
            draftSummary = PlanningDraftSummary(id: draft.id, title: draft.title, exerciseCount: names.count)
        } catch {
            planningDraftError = error.localizedDescription
        }
    }

    @ViewBuilder
    func routeDestination(_ route: ExerciseDetailRoute) -> some View {
        switch route {
        case .exercise(let id):
            if let exercise = ExerciseCatalogSnapshot.exercise(id: id, in: context) {
                if isFind {
                    ExerciseDetailView(
                        exercise: exercise,
                        actionTitle: draftNames.contains(exercise.name.lowercased())
                            ? String(localized: "Added to workout")
                            : String(localized: "Add to workout"),
                        onPick: { addToPlanningDraft($0) },
                        dismissesAfterPick: false)
                        .navigationTransition(.zoom(sourceID: id, in: searchTransition))
                } else {
                    ExerciseDetailView(exercise: exercise, actionTitle: action.detailActionTitle) { picked in
                        completion?(picked)
                        dismiss()
                    }
                    .navigationTransition(.zoom(sourceID: id, in: searchTransition))
                }
            } else {
                ContentUnavailableView(
                    "Exercise unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This exercise is no longer available in the local catalog. Return and try again."))
            }
        case .exerciseInfo(let movement):
            if let entry = catalog.entries.first(where: {
                $0.name.caseInsensitiveCompare(movement) == .orderedSame
            }), let exercise = ExerciseCatalogSnapshot.exercise(id: entry.id, in: context) {
                ExerciseDetailView(exercise: exercise)
            } else {
                ContentUnavailableView(
                    "Exercise unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This exercise is no longer available in the local catalog. Return and try again."))
            }
        case .routine(let planID):
            if let plan = StrengthRoutineLibrary.plan(for: planID) {
                routineDetail(plan)
            } else {
                ContentUnavailableView(
                    "Routine unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This routine is no longer available. Return and try again."))
            }
        case .customRoutine(let id):
            if let routine = customRoutines.first(where: { $0.id == id }),
               let plan = try? CustomRoutineStore.plan(for: routine) {
                routineDetail(plan)
            } else {
                ContentUnavailableView(
                    "Routine unavailable",
                    systemImage: "exclamationmark.triangle",
                    description: Text("This routine is no longer available. Return and try again."))
            }
        case .draft:
            WorkoutDraftView()
        }
    }

    func routineDetail(_ plan: WorkoutPlan) -> some View {
        RoutineDetailView(
            plan: plan,
            onEditorStart: { startRoutinePlan($0) },
            onOpenExercise: { openRoutineExercise(named: $0) },
            onCopy: { copyRoutine(plan) })
    }

    var draftSummaryBar: some View {
        let count = draftSummary?.exerciseCount ?? 0
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(PlanningDraftSummary.countText(count)).font(CadenceType.bodySemibold)
                Text(PlanningDraftSummary.headline(draftSummary))
                    .font(CadenceType.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("find.draftSummary")
            Button("Review workout") { path.append(.draft) }
                .buttonStyle(.borderedProminent)
                .frame(minHeight: 44)
                .accessibilityLabel("Review workout, \(PlanningDraftSummary.countText(count))")
                .accessibilityIdentifier("find.viewDraft")
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(.bar)
    }
}
