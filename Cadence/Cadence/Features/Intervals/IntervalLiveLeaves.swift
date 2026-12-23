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

/// Dark-first interval stage with an optional phase tint band. The high-
/// visibility phase meaning is carried by the WORK/REST pill and text, never
/// color alone.
struct IntervalPhaseBackground: View {
    let runner: IntervalRunner
    let colorBlind: Bool
    let reduceMotion: Bool

    var body: some View {
        ZStack {
            CadenceTheme.background
            VStack(spacing: 0) {
                Spacer()
                Rectangle()
                    .fill(bandColor)
                    .frame(height: 6)
                Spacer()
            }
        }
    }

    private var bandColor: Color {
        switch runner.colorState {
        case .work: return colorBlind ? CadenceTheme.pace : CadenceTheme.cardio
        case .warning: return CadenceTheme.warning
        case .imminent: return reduceMotion ? CadenceTheme.warning : CadenceTheme.destructive
        case .rest: return colorBlind ? CadenceTheme.yoga : CadenceTheme.pace
        case .neutral: return CadenceTheme.textSecondary
        }
    }
}

/// Phase pill and countdown. The only subtree that reads the runner's
/// wall-clock phase values every tick.
struct IntervalPhaseReadout: View {
    let runner: IntervalRunner

    var body: some View {
        let state = runner.colorState
        let label = runner.phaseLabel.isEmpty ? String(localized: "Get Ready") : runner.phaseLabel
        VStack(spacing: 14) {
            Text(pillText(label))
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.onAccent)
                .padding(.horizontal, 14)
                .frame(minHeight: 30)
                .background(pillColor(state), in: Capsule())
                .accessibilityIdentifier("interval.phaseLabel")
            CadenceMetricText(text: Format.duration(runner.phaseRemaining), weight: .heavy)
                .foregroundStyle(CadenceTheme.textPrimary)
                .contentTransition(.numericText())
                .accessibilityIdentifier("interval.countdown")
                .accessibilityValue("\(Int(runner.phaseRemaining)) seconds left")
        }
        .frame(maxWidth: .infinity)
    }

    private func pillText(_ label: String) -> String {
        if label.hasPrefix("Warm") { return String(localized: "Warm-up") }
        if label.hasPrefix("Cool") { return String(localized: "Cool-down") }
        if label.hasPrefix("Rest") || label.hasPrefix("Recover") { return String(localized: "Rest") }
        if label.hasPrefix("Work") || label.hasPrefix("Effort") { return String(localized: "Work") }
        return label
    }

    private func pillColor(_ state: FullScreenColorState) -> Color {
        switch state {
        case .work, .warning, .imminent: return CadenceTheme.cardio
        case .rest: return CadenceTheme.pace
        case .neutral: return CadenceTheme.textSecondary
        }
    }
}

struct IntervalRoundReadout: View {
    let plan: IntervalPlan
    let runner: IntervalRunner

    var body: some View {
        let round = plan.currentWorkRound(atElapsed: runner.elapsed)
        VStack(spacing: 4) {
            Text("Round \(round) of \(plan.workRounds)")
                .cadenceFont(.body)
                .foregroundStyle(CadenceTheme.textSecondary)
            Text("Total left \(Format.duration(runner.overallRemaining))")
                .cadenceFont(.caption)
                .foregroundStyle(CadenceTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Segmented round progress in the top bar (one capsule per work round).
struct IntervalProgressReadout: View {
    let plan: IntervalPlan
    let runner: IntervalRunner

    var body: some View {
        let round = plan.currentWorkRound(atElapsed: runner.elapsed)
        HStack(spacing: 4) {
            ForEach(1...max(1, plan.workRounds), id: \.self) { index in
                Capsule()
                    .fill(index <= round ? CadenceTheme.time
                                         : CadenceTheme.elevated)
                    .frame(height: 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Round \(round) of \(plan.workRounds)")
    }
}

/// Next phase readout: phase name and its countdown.
struct IntervalNextPhaseReadout: View {
    let plan: IntervalPlan
    let runner: IntervalRunner

    var body: some View {
        let boundary = runner.elapsed + runner.phaseRemaining + 0.001
        let next = plan.state(atElapsed: boundary)
        VStack(alignment: .leading, spacing: 4) {
            Text("Next")
                .textCase(.uppercase)
                .tracking(CadenceTheme.sectionLabelTracking)
                .cadenceFont(.sectionLabel)
                .foregroundStyle(CadenceTheme.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: nextPhaseName(next?.phase.kind))
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.time)
                if let next, next.phase.kind != .cooldown {
                    Text(verbatim: Format.duration(next.phaseRemaining - 0.001))
                        .cadenceFont(.title)
                        .monospacedDigit()
                        .foregroundStyle(CadenceTheme.time)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func nextPhaseName(_ kind: IntervalPhaseKind?) -> String {
        switch kind {
        case .work: return String(localized: "Work")
        case .rest: return String(localized: "Rest")
        case .warmup: return String(localized: "Warm-up")
        case .cooldown: return String(localized: "Cool Down")
        case nil: return String(localized: "Done")
        }
    }
}

struct IntervalHRReadout: View {
    let tracker: IntervalHRTracker
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.periodic(from: .now, by: 5)) { context in
            let bpm = model.hrm.currentBPM
            let note = LiveHRPresenter.connectionNote(
                isAppleWatchSource: model.hrm.source == .appleWatch,
                isSampleFresh: model.watchHRConnection.isSampleFresh(now: context.date),
                statusText: model.watchHRStatusText)
            VStack(alignment: .leading, spacing: 4) {
                Text("Heart rate")
                    .textCase(.uppercase)
                    .tracking(CadenceTheme.sectionLabelTracking)
                    .cadenceFont(.sectionLabel)
                    .foregroundStyle(CadenceTheme.textSecondary)
                HStack(alignment: .lastTextBaseline, spacing: 6) {
                    CadenceMetricText(text: bpm.map { "\(Int($0.rounded()))" } ?? "—",
                                      weight: .heavy)
                        .foregroundStyle(CadenceTheme.heartRate)
                    if bpm != nil {
                        Text("bpm")
                            .cadenceFont(.bodySemibold)
                            .foregroundStyle(CadenceTheme.heartRate)
                    }
                }
                if let note {
                    Text(verbatim: note)
                        .cadenceFont(.captionSemibold)
                        .foregroundStyle(CadenceTheme.warning)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("interval.hr.connectionNote")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Interval heart rate"))
            .accessibilityValue(Text(verbatim: bpm.map { "\(Int($0.rounded())) bpm" } ?? "No heart rate"))
            .accessibilityIdentifier("interval.hr")
        }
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
            }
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
