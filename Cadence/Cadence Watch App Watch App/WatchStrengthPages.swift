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
        ZStack {
            WatchTone.canvas.ignoresSafeArea()
            VStack(spacing: 8) {
                WatchPageHeader(title: "Workout")
                Spacer(minLength: 0)
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let time = WatchStrengthControlsTimePresentation.make(
                        elapsed: watchManager.effectiveElapsed,
                        plannedDurationSeconds: plannedDurationSeconds)
                    VStack(spacing: 8) {
                        Text("PAUSED")
                            .font(WatchType.title)
                            .foregroundStyle(.yellow)
                            .opacity(watchManager.isPaused ? 1 : 0)
                            .accessibilityHidden(!watchManager.isPaused)
                            .accessibilityIdentifier("watchStrength.paused")
                        Text("Elapsed")
                            .font(WatchType.caption)
                            .foregroundStyle(WatchTone.secondary)
                        WatchMetricText(text: time.elapsedText)
                            .accessibilityIdentifier("watchStrength.elapsed")
                            .accessibilityLabel(Text("Elapsed \(time.elapsedText)"))
                        if let remaining = time.remainingText {
                            Text("Time remaining")
                                .font(WatchType.caption)
                                .foregroundStyle(WatchTone.secondary)
                            Text(remaining)
                                .font(WatchType.bodyBold)
                                .monospacedDigit()
                                .foregroundStyle(WatchTone.accent)
                                .accessibilityIdentifier("watchStrength.remaining")
                                .accessibilityLabel(Text("Time remaining \(remaining)"))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                if !showingEndConfirmation {
                    controlsBar
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            if showingEndConfirmation {
                endConfirmationOverlay
            }
        }
        .sheet(isPresented: $showingPartners) {
            NavigationStack { WatchPartnersView(model: model) }
        }
    }

    private var controlsBar: some View {
        HStack(spacing: 8) {
            Button {
                WatchHaptics.tap()
                if watchManager.isPaused {
                    watchManager.recordStrengthMeaningfulActivity(.userResume)
                } else {
                    watchManager.recordStrengthMeaningfulActivity(.userPause)
                }
                watchManager.userToggleStrengthPause(origin: .userControl)
            } label: {
                Image(systemName: watchManager.isPaused ? "play.fill" : "pause.fill")
                    .foregroundStyle(.yellow)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(watchManager.isPaused ? Text("Resume") : Text("Pause"))
            .accessibilityIdentifier(watchManager.isPaused ? "watchStrength.resume" : "watchStrength.pause")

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
    }

    private var endConfirmationOverlay: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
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
                Button(role: .destructive) {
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

/// P4 — Heart: live BPM, zone and which sensor it comes from.
struct WatchHeartPage: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var bpmText: String {
        LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText
    }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchSettings.userAge))
    }

    var body: some View {
        VStack(spacing: 8) {
            WatchPageHeader(title: "Heart Rate")
            VStack(spacing: 4) {
                WatchMetricText(text: bpmText)
                    .foregroundStyle(WatchTone.primary)
                    .accessibilityLabel(Text("Heart rate \(bpmText) beats per minute"))
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill")
                    WatchConceptBodyBoldText(text: "BPM")
                }
                .foregroundStyle(WatchTone.heart)
                if !isLuminanceReduced {
                    if let zone = heartZone {
                        WatchConceptBodyBoldText(text: String(localized: "Zone \(zone)"))
                            .foregroundStyle(WatchTone.accent)
                            .accessibilityIdentifier("watchHeart.zone")
                    }
                    WatchZoneSegmentsBar(zone: heartZone)
                        .padding(.horizontal, 12)
                    (watchManager.hrSource == .bluetooth ? Text("Chest strap") : Text("Wrist sensor"))
                        .font(WatchType.caption).foregroundStyle(WatchTone.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .accessibilityIdentifier("watchStrength.heart")
    }
}
