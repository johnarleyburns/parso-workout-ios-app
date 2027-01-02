import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

extension HomeView {
    var homeFavoriteRoutines: [WorkoutPlan] {
        settings.favoriteRoutineIDs.compactMap { PlanCatalog.plan(forKey: $0) }
            .sorted { $0.name < $1.name }
    }

    @ViewBuilder
    var favoritesSection: some View {
        let routines = homeFavoriteRoutines
        if !routines.isEmpty || !favoriteExercises.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Label("Favorites", systemImage: "heart.fill")
                    .cadenceFont(.bodySemibold).foregroundStyle(.pink)
                if !routines.isEmpty {
                    Text("Routines").cadenceFont(.captionSemibold).foregroundStyle(CadenceTheme.textSecondary)
                    ForEach(routines) { plan in
                        NavigationLink {
                            RoutineDetailView(plan: plan, onStart: { plan, ladder in
                                handleEditorStart(EditablePlan.from(
                                    plan: plan, ladder: ladder, unit: settings.unit,
                                    warmupMinutes: settings.warmupMinutes,
                                    cooldownMinutes: settings.cooldownMinutes))
                                path = NavigationPath()
                            })
                        } label: {
                            HStack {
                                Text(plan.name).cadenceFont(.body)
                                Spacer()
                                Image(systemName: "chevron.right").cadenceFont(.caption).foregroundStyle(CadenceTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if !favoriteExercises.isEmpty {
                    Text("Exercises").cadenceFont(.captionSemibold).foregroundStyle(CadenceTheme.textSecondary)
                        .padding(.top, routines.isEmpty ? 0 : 4)
                    ForEach(favoriteExercises) { exercise in
                        NavigationLink { ExerciseDetailView(exercise: exercise) } label: {
                            HStack {
                                Text(exercise.name.localizedExerciseName).cadenceFont(.body)
                                Spacer()
                                Image(systemName: "chevron.right").cadenceFont(.caption).foregroundStyle(CadenceTheme.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceCard()
        }
    }
}
