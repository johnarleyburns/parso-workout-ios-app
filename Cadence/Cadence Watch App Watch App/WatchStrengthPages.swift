import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// P1 — Summary (swipe right): live elapsed time, sets/cardio rings, and one
/// bottom toolbar (pause, guarded finish, partners).
struct WatchStrengthControlsPage: View {
    let model: WatchStrengthFlowModel
    let onFinish: () -> Void
    let onEndNow: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @State private var showingEndConfirmation = false
    @State private var showingPartners = false
    /// The HR coverage summary is intentionally refreshed every 5 seconds, not
    /// on every wrist sample; recomputing it per sample made the whole pager
    /// reevaluate while the user was scrolling another page.
    @State private var summary = WatchLiveSummaryPresentation.make(
        setsCompleted: 0, setsPlanned: 0, cardioMinutes: 0)

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width * 0.82, proxy.size.height * 0.48)
            let lineWidth = max(7, side * 0.10)
            VStack(spacing: 4) {
                ZStack {
                    ring(progress: summary.setsProgress, tint: WatchTone.accent,
                         diameter: side, lineWidth: lineWidth)
                    ring(progress: summary.cardioProgress, tint: WatchTone.cardio,
                         diameter: side * 0.62, lineWidth: lineWidth)
                    // The circle is the workout face: elapsed time and live BPM
                    // inside it, with the wall clock left to the system status bar.
                    VStack(spacing: 0) {
                        TimelineView(.periodic(from: .now, by: 1)) { _ in
                            Text(Duration.seconds(watchManager.effectiveElapsed)
                                .formatted(.time(pattern: .hourMinuteSecond)))
                                .font(.system(.footnote, design: .rounded).weight(.bold))
                                .monospacedDigit()
                        }
                        Label(watchManager.currentBPM.map { "\(Int($0))" } ?? "--",
                              systemImage: "heart.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WatchTone.heart)
                            .accessibilityLabel(Text("Heart rate \(watchManager.currentBPM.map { "\(Int($0))" } ?? "unknown")"))
                    }
                }
                .frame(width: side, height: side)
                .accessibilityHidden(true)
                HStack(spacing: 6) {
                    legend("Sets", value: setsText(summary), tint: WatchTone.accent)
                    legend("Cardio", value: "\(summary.cardioMinutes) min", tint: WatchTone.cardio)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .task {
            while !Task.isCancelled {
                summary = computeLiveSummary()
                try? await Task.sleep(for: .seconds(5))
            }
        }
        // The finish overlay is self-explanatory; the page title behind it must
        // not read "Workout" while the user is confirming the end.
        .navigationTitle(LocalizedStringKey(
            watchManager.isPaused || showingEndConfirmation
                ? "" : WatchStrengthControlsPresentation.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !watchManager.isPaused && !showingEndConfirmation {
                ToolbarItem(placement: .bottomBar) {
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
                                .font(.headline.weight(.bold))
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
                }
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

    private var pausedOverlay: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 10) {
                Text("PAUSED")
                    .font(.system(.title, design: .rounded).weight(.black))
                    .foregroundStyle(.yellow)
                    .accessibilityIdentifier("watchStrength.paused")
                Button {
                    WatchHaptics.tap()
                    watchManager.recordStrengthMeaningfulActivity(.userResume)
                    watchManager.userToggleStrengthPause(origin: .userControl)
                } label: {
                    Image(systemName: "play.fill")
                        .font(.title3.weight(.bold))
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
                    .font(.headline)
                    .multilineTextAlignment(.center)
                Button {
                    showingEndConfirmation = false
                    onFinish()
                } label: {
                    Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishCoolDownTitle))
                        .font(.caption.bold())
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
                        .font(.caption.bold())
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .accessibilityIdentifier("watchStrength.finish.endNow")
                Button(LocalizedStringKey(WatchStrengthControlsPresentation.finishCancelTitle)) {
                    showingEndConfirmation = false
                }
                .buttonStyle(.plain)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("watchStrength.finish.cancel")
            }
            .padding(8)
        }
    }

    private func computeLiveSummary() -> WatchLiveSummaryPresentation {
        let cardio = WatchStrengthHRCoverage.summary(
            samples: watchManager.currentHRSamplesForSummary,
            duration: watchManager.effectiveElapsed,
            profile: watchSettings.resolvedCardioIntensityProfile)
        return WatchLiveSummaryPresentation.make(
            setsCompleted: model.setCount,
            setsPlanned: model.plannedWorkingSetTotal,
            cardioMinutes: cardio?.moderateEquivalentMinutes ?? 0)
    }

    private func setsText(_ summary: WatchLiveSummaryPresentation) -> String {
        summary.setsPlanned > 0
            ? "\(summary.setsCompleted)/\(summary.setsPlanned)"
            : "\(summary.setsCompleted)"
    }

    private func ring(progress: Double, tint: Color, diameter: CGFloat, lineWidth: CGFloat) -> some View {
        ZStack {
            Circle().stroke(tint.opacity(0.25), lineWidth: lineWidth)
            Circle().trim(from: 0, to: progress)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
    }

    private func legend(_ title: LocalizedStringKey, value: String, tint: Color) -> some View {
        VStack(spacing: 0) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(tint)
            Text(value).font(.system(.caption, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title) + Text(verbatim: ": \(value)"))
    }
}

/// P4 — Heart: live BPM, zone, elapsed, and which sensor it comes from.
struct WatchHeartPage: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(spacing: 4) {
            Text(LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(WatchTone.heart)
                .accessibilityLabel(Text("Heart rate \(LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText) beats per minute"))
            Text("BPM").font(.caption2).foregroundStyle(.secondary)
            if !isLuminanceReduced {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(Duration.seconds(watchManager.effectiveElapsed).formatted(.time(pattern: .hourMinuteSecond)))
                        .font(.footnote.monospacedDigit())
                }
                (watchManager.hrSource == .bluetooth ? Text("Chest strap") : Text("Wrist sensor"))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityIdentifier("watchStrength.heart")
    }
}
