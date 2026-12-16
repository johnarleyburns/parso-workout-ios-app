import SwiftUI
import CadenceWorkoutFeatures

/// The coach's auditable reasoning for a suggested Lift. Everything shown here
/// comes from the shared rationale that traveled with the suggestion; the Watch
/// never invents or re-derives the explanation.
struct WatchLiftWhyView: View {
    let presentation: WatchLiftWhyPresentation
    var citationIDs: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                Text(presentation.whyWorkout)
                    .font(WatchType.caption)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("watchLift.why.workout")
                ForEach(presentation.exercises) { exercise in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exercise.exerciseName.localizedExerciseName)
                            .font(WatchType.bodySemibold)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(exercise.whyExercise)
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(exercise.whySetRep)
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                if !citationIDs.isEmpty {
                    WatchCoachLineView(line: WatchCoachLine(text: "Workout sources",
                                                            citationIDs: citationIDs))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(LocalizedStringKey(presentation.title))
        .navigationBarTitleDisplayMode(.inline)
    }
}
