import SwiftUI
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 092 — the iPhone owns the workout; the Watch only
/// records pulse and Stop ends that recording without saving anything.
struct WatchPhoneWorkoutView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var showStopConfirmation = false

    private var bpmTitle: String {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return "— bpm" }
        return "\(WorkoutLayoutPolicy.pulseText(bpm)) bpm"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("On iPhone")
                    .watchBodySemibold()
                    .accessibilityAddTraits(.isHeader)
                WatchTitleSubtitleCard(title: bpmTitle, subtitle: "Recording pulse")
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("Heart rate \(bpmTitle), recording pulse"))
                    .accessibilityIdentifier("watch.phoneWorkout.bpm")
                if watchManager.currentBPM == nil || (watchManager.currentBPM ?? 0) <= 0 {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityLabel(Text("Monitoring heart rate"))
                        .accessibilityIdentifier("watch.phoneWorkout.monitoring")
                }
                WatchTitleSubtitleCard(title: "Finish workout", subtitle: "on your iPhone")
                Button {
                    WatchHaptics.tap()
                    showStopConfirmation = true
                } label: {
                    Text("Stop pulse")
                        .watchBodyBold()
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(WatchTone.surface))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("watch.phoneWorkout.stop")
                Text("This ends the Apple Watch workout without saving it.")
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .confirmationDialog("Stop pulse?", isPresented: $showStopConfirmation, titleVisibility: .visible) {
            Button("Stop pulse", role: .destructive) {
                watchManager.stopWorkout(save: false)
            }
        } message: {
            Text("This ends the Apple Watch workout without saving it.")
        }
        .accessibilityIdentifier("watch.phoneWorkout.active")
        .ownsWatchWorkoutSession()
    }
}
