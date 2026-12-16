import SwiftUI

/// First-launch permission boundary for the Watch app. Keeping this out of the
/// launcher prevents health permission from being buried below workout rows.
struct WatchHealthAuthorizationView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var requesting = false
    @State private var failed = false
    @State private var authorizationReturned = false

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "heart.text.square.fill")
                    .font(WatchType.title)
                    .foregroundStyle(WatchTone.heart)
                Text("Heart Rate Access")
                    .font(WatchType.bodyBold)
                    .multilineTextAlignment(.center)
                Text("Allow access first so Cladiron can show live heart rate and save cardio workouts.")
                    .font(WatchType.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if authorizationReturned {
                    Text(authorized
                         ? "Access is ready. Continue when you are ready to open Cladiron."
                         : "Access was not granted. You can retry or continue without heart rate.")
                        .font(WatchType.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(authorized ? WatchTone.accent : WatchTone.attention)
                        .fixedSize(horizontal: false, vertical: true)
                    if !authorized {
                        Button {
                            authorize()
                        } label: {
                            Label(requesting ? "Requesting…" : "Try Again", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(WatchPillStyle(kind: .secondary))
                        .disabled(requesting)
                        .accessibilityIdentifier("watch.healthAuthorization.retry")
                    }
                    Button("Continue") {
                        watchManager.finishInitialHealthAuthorization()
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watch.healthAuthorization.done")
                } else {
                    Button {
                        authorize()
                    } label: {
                        Label(requesting ? "Requesting…" : "Allow Heart Rate Access",
                              systemImage: "heart.fill")
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .disabled(requesting)
                    .accessibilityIdentifier("watch.healthAuthorization.allow")
                    Button("Continue without heart rate") {
                        watchManager.continueWithoutHealthAuthorization()
                    }
                    .buttonStyle(WatchPillStyle(kind: .secondary, small: true))
                    .accessibilityIdentifier("watch.healthAuthorization.continue")
                }
                if failed && !authorizationReturned {
                    Text("Access was not granted. You can try again or continue without heart rate.")
                        .font(WatchType.caption)
                        .foregroundStyle(WatchTone.attention)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityIdentifier("watch.healthAuthorization")
    }

    private var authorized: Bool {
        watchManager.hrAuthorized || watchManager.workoutShareAuthorized
    }

    private func authorize() {
        requesting = true
        failed = false
        Task {
            let granted = await watchManager.requestWorkoutAuthorization()
            await MainActor.run {
                requesting = false
                authorizationReturned = true
                failed = !granted && !authorized
            }
        }
    }
}
