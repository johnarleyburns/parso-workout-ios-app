import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// P1 — Workout (swipe right): elapsed time, optional time remaining for a
/// timed workout, and the inline pause, guarded finish, and partner controls.
struct WatchStrengthControlsPage: View {
    let model: WatchStrengthFlowModel
    let onFinish: () -> Void
    let onEndNow: () -> Void
    var plannedDurationSeconds: TimeInterval? = nil
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var showingEndConfirmation = false
    @State private var showingPartners = false

    var body: some View {
        VStack(spacing: 2) {
            WatchPageHeader(title: "Workout")
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let time = WatchStrengthControlsTimePresentation.make(
                    elapsed: watchManager.effectiveElapsed,
                    plannedDurationSeconds: plannedDurationSeconds)
                VStack(spacing: 4) {
                    Spacer(minLength: 0)
                    Text("Elapsed")
                    WatchMetricText(text: time.elapsedText)
                        .accessibilityIdentifier("watchStrength.elapsed")
                        .accessibilityLabel(Text("Elapsed \(time.elapsedText)"))
                    if let remaining = time.remainingText {
                        Text("Time remaining")
                        Text(remaining)
                            .font(WatchType.bodyBold)
                            .monospacedDigit()
                            .foregroundStyle(WatchTone.accent)
                            .accessibilityIdentifier("watchStrength.remaining")
                            .accessibilityLabel(Text("Time remaining \(remaining)"))
                    }
                    Spacer(minLength: 0)
                }
                .font(WatchType.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 4)
            if !watchManager.isPaused && !showingEndConfirmation {
                controlsBar
            }
        }
        .overlay {
            if watchManager.isPaused {
                pausedOverlay
            } else if showingEndConfirmation {
                endConfirmationOverlay
            }
        }
        .sheet(isPresented: $showingPartners) {
            NavigationStack { WatchPartnersView(model: model) }
        }
    }

    /// The controls live inside the page instead of a system bottom toolbar:
    /// toolbars reserve different heights on different pages and made the pager
    /// content jump when swiping to BPM.
    private var controlsBar: some View {
        HStack(spacing: 8) {
            Button {
                WatchHaptics.tap()
                watchManager.recordStrengthMeaningfulActivity(.userPause)
                watchManager.userToggleStrengthPause(origin: .userControl)
            } label: {
                Image(systemName: "pause.fill")
                    .foregroundStyle(.yellow)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(Text("Pause"))
            .accessibilityIdentifier("watchStrength.pause")

            Spacer(minLength: 0)

            Button {
                showingEndConfirmation = true
            } label: {
                Image(systemName: WatchPhasePresentation.endSystemImage)
                    .font(WatchType.bodyBold)
                    .foregroundStyle(.red)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(Text("Finish"))
            .accessibilityIdentifier("watchStrength.finish")

            Spacer(minLength: 0)

            Button {
                showingPartners = true
            } label: {
                Image(systemName: "person.2.fill")
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(Text("Partners"))
            .accessibilityIdentifier("watchStrength.partners")
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 4)
    }

    private var pausedOverlay: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 10) {
                Text("PAUSED")
                    .font(WatchType.title)
                    .foregroundStyle(.yellow)
                    .accessibilityIdentifier("watchStrength.paused")
                Button {
                    WatchHaptics.tap()
                    watchManager.recordStrengthMeaningfulActivity(.userResume)
                    watchManager.userToggleStrengthPause(origin: .userControl)
                } label: {
                    Image(systemName: "play.fill")
                        .font(WatchType.title)
                        .foregroundStyle(.green)
                        .frame(minWidth: 48, minHeight: 48)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Resume"))
                .accessibilityIdentifier("watchStrength.resume")
            }
        }
    }

    private var endConfirmationOverlay: some View {
        ZStack {
            Color.black.opacity(0.82).ignoresSafeArea()
            VStack(spacing: 8) {
                Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishConfirmationTitle))
                    .font(WatchType.bodyBold)
                    .multilineTextAlignment(.center)
                Button {
                    showingEndConfirmation = false
                    onFinish()
                } label: {
                    Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishCoolDownTitle))
                        .font(WatchType.captionBold)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)
                .accessibilityIdentifier("watchStrength.finish.coolDown")
                Button {
                    showingEndConfirmation = false
                    onEndNow()
                } label: {
                    Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishEndNowTitle))
                        .font(WatchType.captionBold)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .accessibilityIdentifier("watchStrength.finish.endNow")
                Button(LocalizedStringKey(WatchStrengthControlsPresentation.finishCancelTitle)) {
                    showingEndConfirmation = false
                }
                .buttonStyle(.plain)
                .font(WatchType.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("watchStrength.finish.cancel")
            }
            .padding(8)
        }
    }
}

/// P4 — Heart: live BPM, zone, elapsed, and which sensor it comes from.
struct WatchHeartPage: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(spacing: 2) {
            WatchPageHeader(title: "BPM")
            VStack(spacing: 4) {
                WatchMetricText(text: LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText)
                    .foregroundStyle(WatchTone.heart)
                    .accessibilityLabel(Text("Heart rate \(LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText) beats per minute"))
                Text("BPM").font(WatchType.caption).foregroundStyle(.secondary)
                if !isLuminanceReduced {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(Duration.seconds(watchManager.effectiveElapsed).formatted(.time(pattern: .hourMinuteSecond)))
                            .font(WatchType.body.monospacedDigit())
                    }
                    (watchManager.hrSource == .bluetooth ? Text("Chest strap") : Text("Wrist sensor"))
                        .font(WatchType.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier("watchStrength.heart")
    }
}
