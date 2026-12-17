import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screens 105–107 — routine overview before reviewing the
/// full exercise draft. Shows combined targets, muscles and the review action.
struct WatchRoutineOverviewView: View {
    let routine: WatchStrengthRoutine
    @Environment(\.modelContext) private var context
    @State private var primary: [MuscleGroup] = []
    @State private var supporting: [MuscleGroup] = []
    @State private var reviewRoutine = false

    private var totalSets: Int {
        if let prescriptions = routine.launch.planPayload?.strength?.prescriptions {
            let count = prescriptions.reduce(0) { $0 + $1.sets.count }
            if count > 0 { return count }
        }
        return routine.launch.repLadder.count
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Text("\(routine.exerciseCount) lifts · \(totalSets) \(String(localized: "sets"))")
                    .watchBodyBold()
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                NavigationLink {
                    WatchWorkoutMusclesView(
                        title: "Muscles",
                        primary: primary,
                        supporting: supporting,
                        showsSupportingNames: true)
                } label: {
                    WatchTitleSubtitleCard(
                        title: "Muscles",
                        subtitle: primary.prefix(3).map(\.displayName).joined(separator: " · "),
                        fill: WatchTone.accentSoft,
                        showsChevron: true,
                        subtitleColor: WatchTone.primary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watchRoutine.overview.muscles")
                Button {
                    WatchHaptics.tap()
                    reviewRoutine = true
                } label: {
                    Text("Review")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchRoutine.overview.review")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(routine.name)
        .navigationDestination(isPresented: $reviewRoutine) {
            WatchStrengthPreview(launch: routine.launch)
        }
        .task(id: routine.id) { loadMuscles() }
    }

    private func loadMuscles() {
        var directGroups: [MuscleGroup] = []
        var indirectGroups: [MuscleGroup] = []
        for name in routine.launch.exerciseNames {
            var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
            descriptor.fetchLimit = 1
            guard let exercise = (try? context.fetch(descriptor))?.first else { continue }
            let direct = exercise.directMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.primaryMuscles.isEmpty
                    ? exercise.muscleGroups : exercise.primaryMuscles)
                : exercise.directMuscles
            let indirect = exercise.indirectMuscles.isEmpty
                ? MuscleGroup.canonicalize(exercise.secondaryMuscles)
                : exercise.indirectMuscles
            for group in direct where !directGroups.contains(group) { directGroups.append(group) }
            for group in indirect where !indirectGroups.contains(group) && !directGroups.contains(group) {
                indirectGroups.append(group)
            }
        }
        primary = MuscleGroup.canonicalOrder.filter { directGroups.contains($0) }
        supporting = MuscleGroup.canonicalOrder.filter { indirectGroups.contains($0) && !primary.contains($0) }
    }
}
