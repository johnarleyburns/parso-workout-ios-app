import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// P1 — Workout (swipe right): sets/cardio rings and the inline pause, guarded
/// finish, and partners controls. Elapsed time and HR live on the BPM page.
struct WatchStrengthControlsPage: View {
    let model: WatchStrengthFlowModel
    let onFinish: () -> Void
    let onEndNow: () -> Void
    /// The pager builds sibling pages eagerly; only the visible page should run
    /// its five-second summary loop (which normalizes HR samples).
    var isVisible: Bool = true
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
        VStack(spacing: 2) {
            WatchPageHeader(title: "Workout")
            GeometryReader { proxy in
                let side = min(proxy.size.width * 0.82, proxy.size.height * 0.72)
                let lineWidth = max(7, side * 0.10)
                VStack(spacing: 4) {
                    ZStack {
                        ring(progress: summary.setsProgress, tint: WatchTone.accent,
                             diameter: side, lineWidth: lineWidth)
                        ring(progress: summary.cardioProgress, tint: WatchTone.cardio,
                             diameter: side * 0.62, lineWidth: lineWidth)
                    }
                    .frame(width: side, height: side)
                    .accessibilityHidden(true)
                    HStack(spacing: 6) {
                        legend("Sets", value: setsText(summary), tint: WatchTone.accent)
                        legend("Cardio", value: "\(summary.cardioMinutes) min", tint: WatchTone.cardio)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 2)
            if !watchManager.isPaused && !showingEndConfirmation {
                controlsBar
            }
        }
        .task(id: isVisible) {
            guard isVisible else { return }
            summary = computeLiveSummary()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                summary = computeLiveSummary()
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
                    .frame(minWidth: 44, minHeight: 36)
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
                    .frame(minWidth: 44, minHeight: 36)
            }
            .accessibilityLabel(Text("Finish"))
            .accessibilityIdentifier("watchStrength.finish")

            Spacer(minLength: 0)

            Button {
                showingPartners = true
            } label: {
                Image(systemName: "person.2.fill")
                    .frame(minWidth: 44, minHeight: 36)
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
        VStack(spacing: 2) {
            WatchPageHeader(title: "BPM")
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
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityIdentifier("watchStrength.heart")
    }
}
