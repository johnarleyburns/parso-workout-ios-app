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
    @Environment(\.dismiss) private var dismiss
    @State private var primary: [MuscleGroup] = []
    @State private var supporting: [MuscleGroup] = []
    @State private var reviewRoutine = false
    @State private var startRoutine = false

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
                WatchPrimaryStartButton(title: "Start") {
                    startRoutine = true
                }
                .accessibilityIdentifier("watchRoutine.overview.start")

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
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchRoutine.overview.dismiss")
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
        .navigationDestination(isPresented: $startRoutine) {
            WatchStrengthPreview(launch: routine.launch, autoStart: true)
        }
        .task(id: routine.id) { await loadMuscles() }
    }

    private func loadMuscles() async {
        let names = routine.launch.exerciseNames
        let container = context.container
        let combined = await Task.detached(priority: .userInitiated) {
            let background = ModelContext(container)
            var exercises: [Exercise] = []
            for name in names {
                var descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
                descriptor.fetchLimit = 1
                if let exercise = (try? background.fetch(descriptor))?.first {
                    exercises.append(exercise)
                }
            }
            return WatchWorkoutMusclesView.combinedMuscles(from: exercises)
        }.value
        guard !Task.isCancelled else { return }
        primary = combined.primary
        supporting = combined.supporting
    }
}
