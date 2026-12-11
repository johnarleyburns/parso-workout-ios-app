import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Pre-routine receipt: length, level, and evidence level before the user
/// commits to a long hold sequence.
struct WatchYogaRoutineDetailView: View {
    let plan: YogaRoutinePlan
    let catalog: YogaCatalog

    @State private var startRoutine = false

    private var routine: YogaRoutine? { catalog.routine(plan.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(plan.title)
                    .font(.headline)
                if !plan.summary.isEmpty {
                    Text(plan.summary)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    Label("\(plan.plannedDurationSeconds / 60) min", systemImage: "clock")
                    Text("\(plan.poseCount) poses")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                Text(YogaLevelLabel.localized(plan.level))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Button {
                    startRoutine = true
                } label: {
                    Label("Start", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("watch.mindfulness.start")
                if let routine, !routine.evidenceNote.isEmpty {
                    Text(routine.evidenceNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(plan.title)
        .navigationDestination(isPresented: $startRoutine) {
            WatchYogaRoutinePlayerView(plan: plan)
        }
    }
}
