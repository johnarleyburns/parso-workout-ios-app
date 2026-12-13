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
                    .font(CadenceType.bodySemibold).foregroundStyle(.pink)
                if !routines.isEmpty {
                    Text("Routines").font(CadenceType.captionSemibold).foregroundStyle(.secondary)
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
                                Text(plan.name).font(CadenceType.body)
                                Spacer()
                                Image(systemName: "chevron.right").font(CadenceType.caption).foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                if !favoriteExercises.isEmpty {
                    Text("Exercises").font(CadenceType.captionSemibold).foregroundStyle(.secondary)
                        .padding(.top, routines.isEmpty ? 0 : 4)
                    ForEach(favoriteExercises) { exercise in
                        NavigationLink { ExerciseDetailView(exercise: exercise) } label: {
                            HStack {
                                Text(exercise.name.localizedExerciseName).font(CadenceType.body)
                                Spacer()
                                Image(systemName: "chevron.right").font(CadenceType.caption).foregroundStyle(.tertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .cadenceGlassCard(in: CadenceCardShape.rounded, tint: .pink)
        }
    }
}
