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
            VStack(alignment: .leading, spacing: 6) {
                if !plan.summary.isEmpty {
                    Text(plan.summary)
                        .font(WatchType.body)
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    Label("\(plan.plannedDurationSeconds / 60) min", systemImage: "clock")
                    Text("\(plan.poseCount) poses")
                }
                .font(WatchType.bodySemibold)
                .foregroundStyle(WatchTone.secondary)
                Text(YogaLevelLabel.localized(plan.level))
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.secondary)
                Button {
                    startRoutine = true
                } label: {
                    Label("Start", systemImage: "play.fill")
                        .font(WatchType.bodySemibold)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watch.yoga.start")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle(plan.title)
        .navigationDestination(isPresented: $startRoutine) {
            WatchYogaRoutinePlayerView(plan: plan)
        }
    }
}
