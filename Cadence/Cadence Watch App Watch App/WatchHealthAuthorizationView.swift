import SwiftUI

/// Cladiron Watch v4 screen 091 — first-launch permission boundary for the
/// Watch app. Continues without heart rate when declined.
struct WatchHealthAuthorizationView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var requesting = false
    @State private var failed = false
    @State private var authorizationReturned = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Heart rate")
                    .watchBodySemibold()
                    .accessibilityAddTraits(.isHeader)
                WatchTitleSubtitleCard(title: String(localized: "Read your pulse"), subtitle: String(localized: "during workouts"))
                if authorizationReturned {
                    if authorized {
                        Text("Access is ready. Continue when you are ready to open Cladiron.")
                            .watchCaption()
                            .foregroundStyle(WatchTone.accent)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Access was not granted. You can retry or continue without heart rate.")
                            .watchCaption()
                            .foregroundStyle(WatchTone.attention)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            authorize()
                        } label: {
                            Text(requesting ? "Requesting…" : "Try again")
                                .watchBodyBold()
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(WatchPillStyle(kind: .primary))
                        .disabled(requesting)
                        .accessibilityIdentifier("watch.healthAuthorization.retry")
                    }
                    Button {
                        watchManager.finishInitialHealthAuthorization()
                    } label: {
                        Text("Continue")
                            .watchBodyBold()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .accessibilityIdentifier("watch.healthAuthorization.done")
                    if !authorized {
                        continueWithoutButton
                    }
                } else {
                    Button {
                        authorize()
                    } label: {
                        Text(requesting ? "Requesting…" : "Allow access")
                            .watchBodyBold()
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(WatchPillStyle(kind: .primary))
                    .disabled(requesting)
                    .accessibilityIdentifier("watch.healthAuthorization.allow")
                    continueWithoutButton
                }
                if failed && !authorizationReturned {
                    Text("Access was not granted. You can try again or continue without heart rate.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.attention)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityIdentifier("watch.healthAuthorization")
    }

    private var continueWithoutButton: some View {
        Button {
            WatchHaptics.tap()
            watchManager.continueWithoutHealthAuthorization()
        } label: {
            WatchTitleSubtitleCard(title: String(localized: "Continue without"), showsChevron: true)
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier("watch.healthAuthorization.continue")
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

/// Settings sub-page for the same heart access boundary.
struct WatchHealthAccessView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.dismiss) private var dismiss
    @State private var requesting = false

    private var authorized: Bool {
        watchManager.hrAuthorized || watchManager.workoutShareAuthorized
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                WatchTitleSubtitleCard(title: String(localized: "Read your pulse"), subtitle: String(localized: "during workouts"))
                WatchTitleSubtitleCard(
                    title: String(localized: "Status"),
                    subtitle: authorized ? String(localized: "Allowed") : String(localized: "Not allowed"))
                Button {
                    requesting = true
                    Task {
                        _ = await watchManager.requestWorkoutAuthorization()
                        await MainActor.run { requesting = false }
                    }
                } label: {
                    Text(requesting ? "Requesting…" : "Allow access")
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .disabled(requesting || authorized)
                .accessibilityIdentifier("watchHealthAccess.allow")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchHealthAccess.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Heart rate")
    }
}
