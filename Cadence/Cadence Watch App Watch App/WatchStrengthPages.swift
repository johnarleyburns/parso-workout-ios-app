import SwiftUI
import WatchKit
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch v4 screen 037 / 039 — Controls page in the strength pager: a 2×2 card
/// grid (Pause, Finish, Partners, Sets) while running, or Paused with elapsed,
/// Resume and Finish.
struct WatchStrengthControlsPage: View {
    let model: WatchStrengthFlowModel
    let onFinish: () -> Void
    let onEndNow: () -> Void
    var onShowSets: (() -> Void)? = nil
    var plannedDurationSeconds: TimeInterval? = nil
    @Environment(WatchWorkoutManager.self) private var watchManager
    @State private var showingEndConfirmation = false
    @State private var showingPartners = false

    private var pageTitle: String {
        watchManager.isPaused ? "Paused" : "Controls"
    }

    var body: some View {
        if showingPartners {
            WatchPartnersView(model: model) { showingPartners = false }
        } else {
            controls
        }
    }

    private var controls: some View {
        ZStack {
            WatchTone.canvas.ignoresSafeArea()
            VStack(spacing: 6) {
                if watchManager.isPaused {
                    pausedContent
                } else {
                    controlsGrid
                }
            }
            if showingEndConfirmation {
                endConfirmationOverlay
            }
        }
        .watchScreenTitle(verbatim: pageTitle, showsBack: false)
    }

    private var controlsGrid: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                controlTile("Pause", systemImage: "pause.fill", tint: WatchTone.intervals,
                            identifier: "watchStrength.pause") {
                    watchManager.recordStrengthMeaningfulActivity(.userPause)
                    watchManager.userToggleStrengthPause(origin: .userControl)
                }
                controlTile("Finish", systemImage: WatchPhasePresentation.endSystemImage,
                            tint: WatchTone.heart, identifier: "watchStrength.finish") {
                    showingEndConfirmation = true
                }
                controlTile("Partners", systemImage: "arrow.left.arrow.right",
                            tint: WatchTone.cardio, identifier: "watchStrength.partners") {
                    showingPartners = true
                }
                controlTile("Sets", systemImage: "list.bullet", tint: WatchTone.accent,
                            identifier: "watchStrength.sets") {
                    onShowSets?()
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, WatchControlsLayout.topPadding)
            .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /// Only the time cards follow the clock. Rebuilding the buttons every
    /// second could drop a tap that landed on the tick.
    private var pausedContent: some View {
        ScrollView {
            VStack(spacing: 6) {
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    pausedTimes
                }
                Button("Resume") {
                    WatchHaptics.tap()
                    watchManager.recordStrengthMeaningfulActivity(.userResume)
                    watchManager.userToggleStrengthPause(origin: .userControl)
                }
                .buttonStyle(WatchPillStyle(kind: .primary))
                .accessibilityIdentifier("watchStrength.resume")
                Button {
                    WatchHaptics.tap()
                    showingEndConfirmation = true
                } label: {
                    Text("Finish")
                        .watchBodyBold()
                        .foregroundStyle(WatchTone.heart)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(WatchTone.surface))
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchStrength.finish")
            }
            .padding(.horizontal, 8)
            .padding(.top, WatchControlsLayout.topPadding)
            .padding(.bottom, 4)
        }
    }

    private var pausedTimes: some View {
        let time = WatchStrengthControlsTimePresentation.make(
            elapsed: watchManager.effectiveElapsed,
            plannedDurationSeconds: plannedDurationSeconds)
        return VStack(spacing: 6) {
            WatchTitleSubtitleCard(title: String(localized: "Elapsed"), subtitle: time.elapsedText)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("watchStrength.elapsed")
            if let remaining = time.remainingText {
                WatchTitleSubtitleCard(title: String(localized: "Time remaining"), subtitle: remaining)
                    .accessibilityIdentifier("watchStrength.remaining")
            }
        }
    }

    private func controlTile(_ title: LocalizedStringKey, systemImage: String, tint: Color,
                             identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .watchTitle()
                    .foregroundStyle(tint)
                Text(title)
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.primary)
            }
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier(identifier)
    }

    private var endConfirmationOverlay: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            ScrollView { VStack(spacing: 8) {
                Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishConfirmationTitle))
                    .watchBodyBold()
                    .multilineTextAlignment(.center)
                Button {
                    showingEndConfirmation = false
                    onFinish()
                } label: {
                    Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishCoolDownTitle))
                        .watchCaptionBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(WatchTone.accent)
                .foregroundStyle(.black)
                .accessibilityIdentifier("watchStrength.finish.coolDown")
                Button(role: .destructive) {
                    showingEndConfirmation = false
                    onEndNow()
                } label: {
                    Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishEndNowTitle))
                        .watchCaptionBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .accessibilityIdentifier("watchStrength.finish.endNow")
                Button {
                    showingEndConfirmation = false
                } label: {
                    Text(LocalizedStringKey(WatchStrengthControlsPresentation.finishCancelTitle))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.watchTap)
                .watchCaption()
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("watchStrength.finish.cancel")
            }
            .padding(8) }
        }
    }
}

/// Space between the title row and the first row of control tiles.
enum WatchControlsLayout {
    static let topPadding: CGFloat = 12
}

/// Watch v4 screens 038 / 087 / 052 / 053 — live heart page.
struct WatchHeartPage: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var bpmText: String { LiveHeartRateDisplay(bpm: watchManager.currentBPM).valueText }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchSettings.userAge))
    }

    private var samples: [HRSamplePoint] {
        #if DEBUG
        if WatchScreenshotSupport.isCatalogAutoLaunch || WatchScreenshotSupport.isScreenshotLaunch {
            let live = watchManager.currentHRSamplesForSummary
            if !live.isEmpty { return live }
            return WatchScreenshotData.hrSamples(duration: 754, base: 132)
        }
        #endif
        return watchManager.currentHRSamplesForSummary
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                Text(bpmText)
                    .watchTitle()
                    .monospacedDigit()
                    .foregroundStyle(heartZone == nil ? WatchTone.secondary : WatchTone.heart)
                    .accessibilityLabel(Text("Heart rate \(bpmText) beats per minute"))
                Text("BPM · Zone \(heartZone.map(String.init) ?? "—")")
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.primary)
                    .accessibilityIdentifier("watchHeart.zone")
                if !isLuminanceReduced {
                    WatchLiveHeartChart(samples: samples,
                                        profile: watchSettings.resolvedCardioIntensityProfile,
                                        height: 72)
                        .padding(.horizontal, 2)
                    Text(watchManager.hrSource == .bluetooth ? "Chest strap" : "Wrist sensor")
                        .watchBodySemibold()
                        .foregroundStyle(WatchTone.secondary)
                        .accessibilityIdentifier("watchHeart.sensor")

                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Heart rate", showsBack: false)
        .accessibilityIdentifier("watchStrength.heart")
    }
}

/// Set Entry page content inside the fixed active-strength pager.
struct WatchStrengthSetEntryPage: View {
    let model: WatchStrengthFlowModel

    @ViewBuilder
    var body: some View {
        switch model.stage {
        case .keypad:
            WatchSetKeypadView(model: model)
        case .rest:
            WatchRestView(model: model)
        case .partners:
            WatchPartnersView(model: model)
        default:
            WatchStrengthWaitingCard()
        }
    }
}

/// Set Entry placeholder shown while the active pager waits for a set card.
struct WatchStrengthWaitingCard: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                WatchTitleSubtitleCard(title: String(localized: "Set"), subtitle: String(localized: "Next set"))
                    .accessibilityIdentifier("watchStrength.setEntry.waiting")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
    }
}
