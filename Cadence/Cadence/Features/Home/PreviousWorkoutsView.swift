import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct PreviousWorkoutsView: View {
    let onEditorStart: (EditablePlan) -> Void

    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    private var previous: [WorkoutSession] {
        Array(sessions.lazy.filter { $0.deletedAt == nil && $0.hasSets }.prefix(20))
    }

    var body: some View {
        List {
            if previous.isEmpty {
                ContentUnavailableView("No previous workouts", systemImage: "clock.arrow.circlepath",
                                       description: Text("Complete a strength workout to reuse it as a template."))
            } else {
                ForEach(previous) { session in
                    NavigationLink {
                        WorkoutPlanEditor(plan: .from(session: session), onStart: onEditorStart)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(session.title.isEmpty ? String(localized: "Previous Workout") : session.title)
                                .font(CadenceType.bodySemibold)
                            Text("\(session.date.formatted(date: .abbreviated, time: .omitted)) · \(session.distinctExerciseCount) exercises · \(session.setsCount) sets")
                                .font(CadenceType.caption)
                                .foregroundStyle(CadenceTheme.textSecondary)
                        }
                    }
                    .accessibilityIdentifier("selectWorkout.previous")
                    .accessibilityValue(session.id.uuidString)
                }
            }
        }
        .navigationTitle("Previous Workouts")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("selectWorkout.previousList")
    }
}
