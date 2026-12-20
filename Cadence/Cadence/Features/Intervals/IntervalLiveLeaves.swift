import SwiftUI
import Observation
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures
import CadencePhoneFeatures

/// Session-scoped HR sample collector owned by `IntervalView`. Mutating this
/// reference never invalidates the parent interval shell; only the HR leaf
/// that reads `avgHR` redraws when a new whole-second sample lands.
@Observable
final class IntervalHRTracker {
    private(set) var samples: [HRSamplePoint] = []
    private var lastSecond = -1

    var avgHR: Double? {
        let values = samples.map(\.bpm).filter { $0 > 0 }
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    func replace(_ samples: [HRSamplePoint], lastSecond: Int) {
        self.samples = samples
        self.lastSecond = lastSecond
    }

    func append(bpm: Double, atSecond whole: Int) {
        guard bpm > 0, whole != lastSecond else { return }
        lastSecond = whole
        samples.append(HRSamplePoint(t: TimeInterval(whole), bpm: bpm))
    }
}

private func intervalInk(_ state: FullScreenColorState) -> Color {
    switch state {
    case .work, .warning, .imminent: return .black
    case .rest, .neutral: return .white
    }
}

/// Bright phase background plus the last-3s flash. Uses only its own timeline
/// clock for the blink; no parent @State toggle thrashes the whole screen.
struct IntervalPhaseBackground: View {
    let runner: IntervalRunner
    let colorBlind: Bool
    let reduceMotion: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            phaseColor(at: context.date)
        }
    }

    private func phaseColor(at date: Date) -> Color {
        switch runner.colorState {
        case .work: return colorBlind ? .blue : .green
        case .warning: return .yellow
        case .imminent:
            if reduceMotion { return .yellow }
            let halfSeconds = Int((date.timeIntervalSince1970 * 2).rounded(.down))
            return halfSeconds.isMultiple(of: 2) ? .yellow : .orange
        case .rest: return colorBlind ? .purple : .red
        case .neutral: return colorBlind ? .gray : .blue
        }
    }
}

/// Icon, phase label and countdown. The only subtree that reads the runner's
/// wall-clock phase values every 0.5 s.
struct IntervalPhaseReadout: View {
    let runner: IntervalRunner

    var body: some View {
        let state = runner.colorState
        let ink = intervalInk(state)
        let label = runner.phaseLabel.isEmpty ? String(localized: "Get Ready") : runner.phaseLabel
        VStack(spacing: 10) {
            Image(systemName: icon(state))
                .scaledSystemFont(64, relativeTo: .largeTitle, weight: .bold)
            Text(label.uppercased())
                .cadenceFont(.title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("interval.phaseLabel")
            CadenceMetricText(text: Format.duration(runner.phaseRemaining))
                .contentTransition(.numericText())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("interval.countdown")
                .accessibilityValue("\(Int(runner.phaseRemaining)) seconds left")
        }
        .foregroundStyle(ink)
    }

    private func icon(_ state: FullScreenColorState) -> String {
        switch state {
        case .work, .warning, .imminent: return "bolt.fill"
        case .rest: return "pause.circle.fill"
        case .neutral: return "figure.cooldown"
        }
    }
}

struct IntervalRoundReadout: View {
    let plan: IntervalPlan
    let runner: IntervalRunner

    var body: some View {
        let round = plan.currentWorkRound(atElapsed: runner.elapsed)
        VStack(spacing: 4) {
            Text("Round \(round)/\(plan.workRounds)")
            Text("Total left \(Format.duration(runner.overallRemaining))")
        }
        .cadenceFont(.bodySemibold)
        .opacity(0.9)
        .foregroundStyle(intervalInk(runner.colorState))
    }
}

struct IntervalProgressReadout: View {
    let plan: IntervalPlan
    let runner: IntervalRunner

    var body: some View {
        let elapsed = runner.elapsed
        let progress = plan.totalDuration > 0
            ? min(1, max(0, elapsed / plan.totalDuration)) : 0
        ProgressView(value: progress)
            .tint(intervalInk(runner.colorState))
    }
}

struct IntervalHRReadout: View {
    let tracker: IntervalHRTracker
    @Environment(AppModel.self) private var model

    var body: some View {
        let bpm = model.hrm.currentBPM
        let zone: Int = {
            guard let bpm, bpm > 0 else { return 0 }
            return CardioMath.hrZone(bpm: bpm, maxHR: CardioMath.defaultMaxHR(age: nil))
        }()
        WatchAwareLiveHRBigView(
            bpm: bpm,
            zone: zone,
            avgHR: tracker.avgHR,
            idPrefix: "interval",
            label: String(localized: "Interval heart rate"))
    }
}

struct IntervalAddMinuteButton: View {
    let runner: IntervalRunner

    var body: some View {
        if runner.phaseKind == .warmup || runner.phaseKind == .cooldown {
            Button {
                runner.addTime(60)
            } label: {
                Label("1 min", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(CadenceSecondaryButtonStyle())
            .accessibilityIdentifier("interval.addMinute")
            .accessibilityLabel("Add one minute")
        }
    }
}

struct IntervalPhaseChangeObserver: View {
    let runner: IntervalRunner
    let onChange: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onChange(of: runner.currentPhaseID) { _, _ in onChange() }
    }
}

struct IntervalCountdownOverlay: View {
    let runner: IntervalRunner
    let preStartSecond: Int?

    var body: some View {
        if let digit = preStartSecond ?? runner.startCountdownSecond {
            ZStack {
                Color.black.opacity(0.75).ignoresSafeArea()
                VStack(spacing: 12) {
                    Text("Get Ready").fontWeight(.semibold)
                    Text("\(digit)")
                        .scaledSystemFont(200, relativeTo: .largeTitle, weight: .black, design: .rounded)
                        .monospacedDigit()
                        .accessibilityIdentifier("interval.getReadyDigit")
                }
                .foregroundStyle(.white)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Get ready, \(digit)")
        }
    }
}
