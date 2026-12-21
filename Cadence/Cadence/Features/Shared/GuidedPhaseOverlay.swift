import SwiftUI
import Combine
import CadenceCore

/// A guided warm-up / cool-down timer shown over a workout (SPEC §4.8
/// `CardioWarm`/`CardioCool`): phase pill, hero countdown, optional live HR and
/// next label, +1 min / Pause chips, and one full-width Skip (warm-up) or End
/// (cool-down). Timing stays wall-clock based via `PhaseCountdownClock`.
struct GuidedPhaseOverlay: View {
    /// Warm-up is primarily a cardio task, so it promotes the live metric and
    /// demotes the countdown. Cool-down keeps the timer as the hero.
    enum Emphasis: Equatable {
        case timer
        case liveMetric
    }

    let title: String
    let minutes: Int
    var tint: Color = .green
    var idPrefix: String
    /// Play a transition bell when this phase begins (batch 7 item 9).
    var soundsEnabled: Bool = false
    var emphasis: Emphasis = .timer
    /// Warm-up's pause action is the universally understood glyph; cool-down
    /// keeps its label.
    var pauseShowsTitle: Bool = true
    /// The phase's second action matches the workout dock: warm-up skips ahead,
    /// cool-down ends the workout.
    var finishTitle: String = String(localized: "Skip")
    /// The phase action glyph: `chevron.forward.2` for warm-up skip, the square
    /// stop icon for cool-down End.
    var finishSystemImage: String = "stop.fill"
    var finishTint: Color = .red
    let onFinish: (_ elapsedSeconds: Int) -> Void
    let onSkip: ((_ elapsedSeconds: Int) -> Void)?
    /// Optional caller-owned live metric (e.g. heart rate), rendered under the
    /// clock as `<prefix>.liveHR`. The HR source stays at the call site; the
    /// overlay adds no acquisition of its own.
    let liveMetric: AnyView?
    var subtitle: String? = nil
    var nextLabel: String? = nil
    @Environment(\.scenePhase) private var scenePhase

    private let total: Int
    @State private var countdown: PhaseCountdownClock
    @State private var now = Date()
    @State private var finished = false

    init(title: String, minutes: Int, tint: Color = .green,
         idPrefix: String, soundsEnabled: Bool = false,
         emphasis: Emphasis = .timer,
         pauseShowsTitle: Bool = true,
         finishTitle: String = String(localized: "Skip"),
         finishSystemImage: String = "stop.fill",
         finishTint: Color = .red,
         onFinish: @escaping (_ elapsedSeconds: Int) -> Void,
         onSkip: ((_ elapsedSeconds: Int) -> Void)? = nil,
         liveMetric: AnyView? = nil,
         subtitle: String? = nil,
         nextLabel: String? = nil) {
        self.liveMetric = liveMetric
        self.subtitle = subtitle
        self.nextLabel = nextLabel
        self.title = title
        self.minutes = minutes
        self.tint = tint
        self.idPrefix = idPrefix
        self.soundsEnabled = soundsEnabled
        self.emphasis = emphasis
        self.pauseShowsTitle = pauseShowsTitle
        self.finishTitle = finishTitle
        self.finishSystemImage = finishSystemImage
        self.finishTint = finishTint
        self.onFinish = onFinish
        self.onSkip = onSkip
        let seconds = max(1, minutes) * 60
        self.total = seconds
        _countdown = State(initialValue: PhaseCountdownClock(total: TimeInterval(seconds)))
    }

    private var paused: Bool { countdown.isPaused }

    /// Whole seconds remaining, rounded up so a fresh phase shows its full length
    /// and only drops after a full second elapses.
    private var remaining: Int { Int(countdown.remaining(now: now).rounded(.up)) }

    /// Seconds actually consumed so far, for history reporting.
    private var consumedSeconds: Int { Int(countdown.consumed(now: now).rounded()) }

    private var clock: String {
        String(format: "%d:%02d", remaining / 60, remaining % 60)
    }

    private var phaseAccent: Color {
        tint == .orange ? CadenceTheme.cardio : tint
    }

    private var finishFill: Color {
        finishSystemImage == "stop.fill" ? finishTint : phaseAccent
    }

    var body: some View {
        ZStack {
            CadenceTheme.background.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Text(verbatim: title)
                    .textCase(.uppercase)
                    .tracking(CadenceTheme.sectionLabelTracking)
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(phaseAccent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 30)
                    .background(phaseAccent.opacity(0.16), in: Capsule())
                    .accessibilityIdentifier("\(idPrefix).title")
                CadenceMetricText(text: clock)
                    .foregroundStyle(CadenceTheme.time)
                    .contentTransition(.numericText())
                    .padding(.top, 12)
                    .accessibilityIdentifier("\(idPrefix).remaining")
                if let subtitle, !subtitle.isEmpty {
                    Text(verbatim: subtitle)
                        .cadenceFont(.body)
                        .foregroundStyle(CadenceTheme.textSecondary)
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
                if liveMetric != nil || nextLabel != nil {
                    HStack(alignment: .top, spacing: 16) {
                        if let liveMetric {
                            VStack(alignment: .leading, spacing: 4) {
                                CadenceSectionLabel("Heart rate")
                                liveMetric
                                    .accessibilityIdentifier("\(idPrefix).liveHR")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if let nextLabel, !nextLabel.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                CadenceSectionLabel("Next")
                                Text(verbatim: nextLabel)
                                    .cadenceFont(.title)
                                    .foregroundStyle(CadenceTheme.cardio)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.bottom, 24)
                }
                HStack(spacing: 12) {
                    Button {
                        addTime(60)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .cadenceFont(.captionSemibold)
                            Text("+1 min")
                                .cadenceFont(.bodySemibold)
                        }
                        .foregroundStyle(CadenceTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: CadenceTheme.hitTarget)
                        .background(CadenceTheme.card, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(idPrefix).addMinute")
                    .accessibilityLabel("Add 1 minute")

                    Button {
                        let ref = Date()
                        if countdown.isPaused { countdown.resume(now: ref) }
                        else { countdown.pause(now: ref) }
                        now = ref
                    } label: {
                        if pauseShowsTitle {
                            Text(paused ? "Resume" : "Pause")
                                .cadenceFont(.bodySemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .padding(.horizontal, 18)
                                .frame(minHeight: CadenceTheme.hitTarget)
                                .background(CadenceTheme.card, in: Capsule())
                        } else {
                            Image(systemName: paused ? "play.fill" : "pause.fill")
                                .cadenceFont(.captionSemibold)
                                .foregroundStyle(CadenceTheme.textPrimary)
                                .frame(minWidth: CadenceTheme.hitTarget,
                                       minHeight: CadenceTheme.hitTarget)
                                .background(CadenceTheme.card, in: Capsule())
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(idPrefix).pause")
                    .accessibilityLabel(paused ? "Resume" : "Pause")
                }
                .padding(.bottom, 18)
                Button {
                    guard !finished else { return }
                    finished = true
                    (onSkip ?? onFinish)(consumedSeconds)
                } label: {
                    if finishTitle.isEmpty {
                        Image(systemName: finishSystemImage)
                            .cadenceFont(.title)
                            .frame(maxWidth: .infinity)
                    } else {
                        Text(verbatim: finishTitle)
                            .frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(CadencePrimaryButtonStyle(
                    tint: finishFill,
                    minHeight: CGFloat(CadenceTheme.primaryButtonHeight),
                    labelFont: CadenceType.primaryAction))
                .accessibilityIdentifier("\(idPrefix).skip")
                .accessibilityLabel(finishTitle.isEmpty ? "Finish" : finishTitle)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(CadenceTheme.textPrimary)
            .padding(CadenceTheme.pagePaddingCompact)
        }
        // Keep the screen awake through the whole warm-up / cool-down timer.
        .keepAwake()
        // Beep sequence as the phase begins (entering warm-up / cool-down).
        .onAppear {
            // Anchor the start to now, so the full duration is honored regardless
            // of any delay between init and appearance.
            countdown = PhaseCountdownClock(total: TimeInterval(total))
            now = Date()
            finished = false
            WorkoutCues.singleStart(enabled: soundsEnabled)
        }
        // A view-owned sleep loop refreshes once a second so the visible
        // second changes even if a shared Timer publisher is coalesced by the
        // system, without redrawing the whole overlay four times a second.
        // The clock itself is wall-clock based, so backgrounding cannot drift.
        .task {
            while !Task.isCancelled {
                let date = Date()
                now = date
                if !finished, !countdown.isPaused, countdown.isFinished(now: date) {
                    finished = true
                    onFinish(total)
                }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Locking/backgrounding is not a user pause. Refresh from the
            // wall-clock immediately on return; PhaseCountdownClock itself
            // continues across inactive/background spans.
            if phase == .active { now = Date() }
        }
    }

    private func addTime(_ seconds: TimeInterval) {
        let ref = Date()
        countdown.addTime(seconds, now: ref)
        now = ref
    }
}
