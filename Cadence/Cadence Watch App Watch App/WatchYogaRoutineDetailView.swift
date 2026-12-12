import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Pre-routine receipt: length and level before the user commits to a long
/// hold sequence.
struct WatchYogaRoutineDetailView: View {
    let plan: YogaRoutinePlan

    @State private var startRoutine = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(plan.title)
                    .font(WatchType.title)
                if !plan.summary.isEmpty {
                    Text(plan.summary)
                        .font(WatchType.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    Label("\(plan.plannedDurationSeconds / 60) min", systemImage: "clock")
                    Text("\(plan.poseCount) poses")
                }
                .font(WatchType.caption)
                .foregroundStyle(.secondary)
                Text(YogaLevelLabel.localized(plan.level))
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(.secondary)
                Button {
                    startRoutine = true
                } label: {
                    Label("Start", systemImage: "play.fill")
                        .font(WatchType.title)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("watch.yoga.start")
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(plan.title)
        .navigationDestination(isPresented: $startRoutine) {
            WatchYogaRoutinePlayerView(plan: plan)
        }
    }
}
