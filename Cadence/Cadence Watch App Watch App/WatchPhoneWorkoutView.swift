import SwiftUI
import CadenceWorkoutFeatures

struct WatchPhoneWorkoutView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var showStopConfirmation = false

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Label("Workout on iPhone", systemImage: "iphone.and.arrow.forward")
                    .font(WatchType.bodyBold)
                    .multilineTextAlignment(.center)
                if let bpm = watchManager.currentBPM, bpm > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "heart.fill")
                            .foregroundStyle(WatchTone.heart)
                        WatchMetricText(text: WorkoutLayoutPolicy.pulseText(bpm), baseSize: 36)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("Heart rate \(WorkoutLayoutPolicy.pulseText(bpm)) beats per minute"))
                    .accessibilityIdentifier("watch.phoneWorkout.bpm")
                } else {
                    ProgressView("Monitoring heart rate")
                        .accessibilityIdentifier("watch.phoneWorkout.monitoring")
                }
                Text("Recording heart rate. Finish on iPhone.")
                    .font(WatchType.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("This ends the Apple Watch workout without saving it.")
                    .font(WatchType.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(role: .destructive) {
                    showStopConfirmation = true
                } label: {
                    Text("Stop heart-rate recording")
                }
                .buttonStyle(WatchPillStyle(kind: .destructive))
                .accessibilityIdentifier("watch.phoneWorkout.stop")
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .confirmationDialog("Stop heart-rate recording?", isPresented: $showStopConfirmation, titleVisibility: .visible) {
            Button("Stop recording", role: .destructive) {
                watchManager.stopWorkout(save: false)
            }
        } message: {
            Text("This ends the Apple Watch workout without saving it.")
        }
        .accessibilityIdentifier("watch.phoneWorkout.active")
        .ownsWatchWorkoutSession()
    }
}
