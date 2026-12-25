import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 068 — routine details: every pose with its photo
/// and Sanskrit name; open a pose for its guide or start the custom flow.
struct WatchYogaRoutineDetailView: View {
    let plan: YogaRoutinePlan

    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @State private var startRoutine = false

    var body: some View {
        ScrollView {
            // Lazy, so opening a long routine never builds every pose at once.
            LazyVStack(spacing: 6) {
                startButton(identifier: "watch.yoga.start.top")
                ForEach(plan.steps) { step in
                    NavigationLink {
                        WatchYogaPoseGuideView(pose: step.pose)
                    } label: {
                        poseRow(step)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.yoga.detail.pose.\(step.id)")
                }
                startButton(identifier: "watch.yoga.start")

                if !plan.summary.isEmpty {
                    Text(plan.summary)
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchYogaRoutineDetail.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(verbatim: plan.title)
        .navigationDestination(isPresented: $startRoutine) {
            WatchYogaRoutinePlayerView(plan: plan)
        }
    }

    private func startButton(identifier: String) -> some View {
        Button {
            WatchHaptics.tap()
            startRoutine = true
        } label: {
            Text("Start · \(plan.durationMinutes) min")
                .watchBodyBold()
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(WatchTone.yoga))
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier(identifier)
        .padding(.top, 2)
    }

    private func poseRow(_ step: YogaRoutinePlan.Step) -> some View {
        HStack(alignment: .top, spacing: 8) {
            WatchYogaScaledThumbnail(media: step.pose.media)
            VStack(alignment: .leading, spacing: 1) {
                Text(step.pose.text(for: locale.identifier).name)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(step.pose.sanskritName)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .contentShape(Rectangle())
    }
}
