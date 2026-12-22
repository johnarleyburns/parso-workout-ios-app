import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

enum WatchIntervalTint {
    static func tint(for runner: IntervalRunner) -> Color {
        switch runner.phaseKind {
        case .work:
            switch runner.colorState {
            case .warning, .imminent: return WatchTone.intervals
            default: return WatchTone.heart
            }
        case .rest:
            return WatchTone.cardio
        case .warmup:
            return WatchTone.warmUp
        case .cooldown:
            return WatchTone.coolDown
        case nil:
            return WatchTone.accent
        }
    }

    static func phaseProgress(_ runner: IntervalRunner) -> Double {
        guard runner.phaseDuration > 0 else { return 0 }
        return min(1, max(0, 1 - runner.phaseRemaining / runner.phaseDuration))
    }

    static func formatTime(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

/// Cladiron Watch v4 screens 058 / 061 — warm-up and cool-down faces with the
/// shared timer, pulse, progress bar and circular pause/skip/+1 controls.
struct WatchIntervalPhaseTimerFace: View {
    let runner: IntervalRunner
    let onPause: () -> Void
    let onSkip: () -> Void
    let onAddMinute: () -> Void
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var isWarmup: Bool { runner.phaseKind == .warmup }
    private var tint: Color { isWarmup ? WatchTone.warmUp : WatchTone.coolDown }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchSettings.userAge))
    }

    private var heartText: String {
        let bpm = watchManager.currentBPM.map { "\(Int($0)) BPM" } ?? "-- BPM"
        guard let zone = heartZone else { return bpm }
        return "\(bpm) · Z\(zone)"
    }

    private var pageTitle: String {
        isWarmup ? String(localized: "Warm-up") : String(localized: "Cool-down")
    }

    var body: some View {
        ZStack {
            WatchTone.canvas.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 6) {
                    WatchMetricText(text: WatchIntervalTint.formatTime(runner.phaseRemaining))
                        .accessibilityIdentifier("intervalCountdown")
                    HStack(spacing: 4) {
                        Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
                        Text(verbatim: heartText).monospacedDigit()
                    }
                    .watchBodySemibold()
                    WatchLinearProgressBar(progress: WatchIntervalTint.phaseProgress(runner), tint: tint)
                        .padding(.horizontal, 4)
                        .padding(.top, 2)
                    WatchCardioTimingRow(
                        elapsedText: WatchIntervalTint.formatTime(runner.elapsed),
                        remainingText: WatchIntervalTint.formatTime(runner.overallRemaining),
                        elapsedIdentifier: "watchInterval.elapsed",
                        remainingIdentifier: "watchInterval.remaining")
                        .padding(.horizontal, 4)
                    if !isLuminanceReduced && runner.isPaused {
                        Text("PAUSED")
                            .watchBodyBold()
                            .foregroundStyle(WatchTone.intervals)
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 64)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            floatingToolbar
        }
        .watchScreenTitle(ticker: pageTitle, showsBack: false)
        .accessibilityElement(children: .contain)
    }

    /// Floating translucent capsule keeps pause / skip / +1 above the scroll
    /// content on the warm-up and cool-down interval faces.
    private var floatingToolbar: some View {
        HStack(spacing: 10) {
            phaseControlButton(systemImage: runner.isPaused ? "play.fill" : "pause.fill",
                               tint: tint,
                               accessibilityLabel: runner.isPaused ? Text("Resume") : Text("Pause"),
                               identifier: "watchInterval.phasePause",
                               action: onPause)
            phaseControlButton(systemImage: "chevron.forward.2",
                               tint: tint,
                               accessibilityLabel: Text("Skip"),
                               identifier: "watchInterval.phaseSkip",
                               action: onSkip)
            phaseControlButton(text: "+1",
                               tint: tint,
                               accessibilityLabel: Text("Add one minute"),
                               identifier: "watchInterval.phaseAdd",
                               action: onAddMinute)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(WatchTone.surfaceRaised, lineWidth: 1))
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
        .accessibilityIdentifier("watchInterval.phaseFloatingToolbar")
    }

    private func phaseControlButton(systemImage: String? = nil, text: String? = nil,
                                    tint: Color, accessibilityLabel: Text,
                                    identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            Group {
                if let systemImage {
                    Image(systemName: systemImage).watchTitle()
                } else if let text {
                    Text(verbatim: text).watchBodyBold()
                }
            }
            .foregroundStyle(tint)
            .frame(width: 48, height: 48)
            .background(Circle().fill(WatchTone.surface))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier(identifier)
    }
}

/// Cladiron Watch v4 screens 059 / 060 — work and recovery faces.
struct WatchIntervalWorkRestFace: View {
    let plan: IntervalPlan
    let kind: String
    let spec: WorkoutConfigurationSpec?
    let runner: IntervalRunner
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchSettings
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    private var tint: Color { WatchIntervalTint.tint(for: runner) }
    private var titleLine: String {
        WatchIntervalTitlePresentation.title(cardioType: kind, intervalName: plan.name)
    }
    private var isBoxing: Bool {
        kind.localizedCaseInsensitiveContains("boxing") || plan.name.localizedCaseInsensitiveContains("boxing")
    }

    private var heartZone: Int? {
        guard let bpm = watchManager.currentBPM, bpm > 0 else { return nil }
        return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: watchSettings.userAge))
    }

    private var heartText: String {
        let bpm = watchManager.currentBPM.map { "\(Int($0)) BPM" } ?? "-- BPM"
        guard let zone = heartZone else { return bpm }
        return "\(bpm) · Z\(zone)"
    }

    private var phaseHeadline: String {
        guard let phaseKind = runner.phaseKind else { return String(localized: "Complete") }
        let rounds = plan.workRounds
        let round = max(1, plan.currentWorkRound(atElapsed: runner.elapsed))
        switch phaseKind {
        case .work:
            return isBoxing
                ? String(localized: "Round \(round) of \(rounds)")
                : String(localized: "Work · Round \(round)/\(rounds)")
        case .rest:
            return isBoxing
                ? String(localized: "Rest · \(round) of \(rounds)")
                : String(localized: "Rest · Round \(round)/\(rounds)")
        case .warmup: return String(localized: "Warm-up")
        case .cooldown: return String(localized: "Cool-down")
        }
    }

    private var currentPhaseIndex: Int {
        guard let id = runner.currentPhaseID,
              let index = plan.phases.firstIndex(where: { $0.id == id }) else { return 0 }
        return index
    }

    private var nextSummary: (label: String, duration: String)? {
        let index = currentPhaseIndex + 1
        guard runner.phaseKind != nil, plan.phases.indices.contains(index) else { return nil }
        let phase = plan.phases[index]
        let label: String
        switch phase.kind {
        case .work:
            let round = plan.phases[0...index].filter { $0.kind == .work }.count
            label = isBoxing
                ? String(localized: "Round \(max(1, round))")
                : String(localized: "Work \(max(1, round))/\(plan.workRounds)")
        case .rest: label = String(localized: "Rest")
        case .warmup: label = String(localized: "Warm-up")
        case .cooldown: label = String(localized: "Cool-down")
        }
        let duration = phase.kind == .work ? "" : WatchIntervalTint.formatTime(phase.duration)
        return (label, duration)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                Text(phaseHeadline)
                    .watchBodyBold()
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.horizontal, 4)
                WatchMetricText(text: WatchIntervalTint.formatTime(runner.phaseRemaining),
                                baseSize: 32)
                    .accessibilityIdentifier("intervalCountdown")
                if !isLuminanceReduced {
                    HStack(spacing: 4) {
                        Image(systemName: "heart.fill").foregroundStyle(WatchTone.heart)
                        Text(verbatim: heartText).monospacedDigit()
                    }
                    .watchBodySemibold()
                    WatchLinearProgressBar(progress: WatchIntervalTint.phaseProgress(runner), tint: tint)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)
                    WatchCardioTimingRow(
                        elapsedText: WatchIntervalTint.formatTime(runner.elapsed),
                        remainingText: WatchIntervalTint.formatTime(runner.overallRemaining),
                        elapsedIdentifier: "watchInterval.elapsed",
                        remainingIdentifier: "watchInterval.remaining")
                        .padding(.horizontal, 4)
                    if let nextSummary {
                        WatchConceptNextPhaseLine(label: nextSummary.label, duration: nextSummary.duration)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("watchInterval.next")
                    }
                    if spec?.usesGPS == true {
                        Label(Format.distance(watchManager.distanceMeters), systemImage: "location.fill")
                            .watchCaptionSemibold()
                            .accessibilityIdentifier("watchInterval.distance")
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .padding(.horizontal, 8)
            .padding(.top, 2)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: titleLine, showsBack: false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: Text {
        let base = Text("\(phaseHeadline), \(WatchIntervalTint.formatTime(runner.phaseRemaining)) left, \(titleLine)")
        let pulse: Text
        if let bpm = watchManager.currentBPM, bpm > 0 {
            pulse = Text("Heart rate \(Int(bpm)) beats per minute")
        } else {
            pulse = Text("Heart rate unavailable")
        }
        if let zone = heartZone {
            return base + Text(verbatim: ", ") + pulse + Text(verbatim: " · ") + Text(verbatim: "Z\(zone)")
        }
        return base + Text(verbatim: ", ") + pulse
    }
}

/// Interval controls page: Pause/Resume, End, Skip phase, add one minute.
struct WatchIntervalControlsPage: View {
    let runner: IntervalRunner
    let onPause: () -> Void
    let onEnd: () -> Void
    let onSkip: () -> Void
    let onAddMinute: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            ScrollView {
                VStack(spacing: 6) {
                    WatchCardioTimingRow(
                        elapsedText: WatchIntervalTint.formatTime(runner.elapsed),
                        remainingText: WatchIntervalTint.formatTime(runner.overallRemaining),
                        elapsedIdentifier: "watchInterval.controls.elapsed",
                        remainingIdentifier: "watchInterval.controls.remaining")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        controlTile(runner.isPaused ? "Resume" : "Pause",
                                    systemImage: runner.isPaused ? "play.fill" : "pause.fill",
                                    tint: .yellow,
                                    identifier: "watchInterval.pause", action: onPause)
                        controlTile("End", systemImage: WatchPhasePresentation.endSystemImage,
                                    destructive: true,
                                    identifier: "watchInterval.end", action: onEnd)
                        controlTile("Skip phase", systemImage: "forward.end.fill",
                                    tint: WatchTone.intervals,
                                    identifier: "watchInterval.skip", action: onSkip)
                        controlTile("1 min", systemImage: "plus",
                                    tint: WatchTone.accent,
                                    identifier: "watchInterval.addMinute", action: onAddMinute)
                    }
                }
                .padding(.horizontal, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Controls", showsBack: false)
    }

    private func controlTile(_ title: LocalizedStringKey, systemImage: String,
                             destructive: Bool = false, tint: Color = .primary,
                             identifier: String, action: @escaping () -> Void) -> some View {
        Button {
            WatchHaptics.tap()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .watchTitle()
                    .foregroundStyle(destructive ? WatchTone.heart : tint)
                Text(title)
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(WatchTone.surface))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
