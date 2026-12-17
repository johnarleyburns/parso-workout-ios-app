import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 068 — routine details: every pose with its photo
/// and Sanskrit name; open a pose for its guide or start the custom flow.
struct WatchYogaRoutineDetailView: View {
    let plan: YogaRoutinePlan

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var startRoutine = false

    private var minutes: Int { max(1, Int((Double(plan.plannedDurationSeconds) / 60).rounded(.up))) }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(plan.steps) { step in
                    NavigationLink {
                        WatchYogaPoseGuideView(pose: step.pose)
                    } label: {
                        poseRow(step)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("watch.yoga.detail.pose.\(step.id)")
                }
                Button {
                    WatchHaptics.tap()
                    startRoutine = true
                } label: {
                    Text("Start · \(minutes) min")
                        .watchBodyBold()
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(WatchTone.yoga))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.yoga.start")
                .padding(.top, 2)

                if !plan.summary.isEmpty {
                    Text(plan.summary)
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(plan.title)
        .navigationDestination(isPresented: $startRoutine) {
            WatchYogaRoutinePlayerView(plan: plan, onDone: {
                startRoutine = false
                dismiss()
            })
        }
    }

    private func poseRow(_ step: YogaRoutinePlan.Step) -> some View {
        HStack(spacing: 8) {
            WatchYogaMediaView(media: step.pose.media, cornerRadius: 8)
                .frame(width: 48, height: 44)
            VStack(alignment: .leading, spacing: 1) {
                Text(step.pose.text(for: locale.identifier).name)
                    .watchBodySemibold()
                    .foregroundStyle(WatchTone.primary)
                    .lineLimit(1)
                Text(step.pose.sanskritName)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
        .contentShape(Rectangle())
    }
}
