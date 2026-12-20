import SwiftUI
import Combine
import Observation
import CadenceFeatures
import CadenceWorkoutFeatures

/// The "Rest · 0:47" pill at the top of the session screen.
struct RestTimerBar: View {
    @Bindable var model: RestTimerModel
    var nextUpText: String? = nil
    let onComplete: () -> Void
    let onChange: (Date?) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    timerLabel
                    Spacer(minLength: 8)
                    timerButtons
                }
                VStack(alignment: .leading, spacing: 8) {
                    timerLabel
                    HStack(spacing: 8) {
                        timerButtons
                    }
                }
            }
            if let nextUpText {
                Text(nextUpText)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("rest.nextUp")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(CadenceTheme.surface,
                    in: RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: CadenceTheme.cardRadius, style: .continuous)
                .strokeBorder(CadenceTheme.separator, lineWidth: 1)
        }
        .overlay(alignment: .bottom) {
            ProgressView(value: model.progress)
                .padding(.horizontal, 32)
                .opacity(reduceMotion ? 0 : 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rest.bar")
        .accessibilityLabel("Rest timer, \(model.remaining) seconds remaining")
        .accessibilityValue(Format.clock(model.remaining))
        .accessibilityAction(named: "Add 30 seconds") {
            model.add(30)
            onChange(model.endsAt)
        }
        .accessibilityAction(named: "Skip rest") {
            model.skip()
            onChange(nil)
        }
        .onReceive(timer) { _ in
            let wasRunning = model.isRunning
            let previousEnd = model.endsAt
            model.tick()
            // Publish only a real end-time change (start/extend/skip/finish).
            // Calling onChange every second mutated ActiveWorkoutModel and
            // re-rendered the whole root/session hierarchy while resting.
            if model.endsAt != previousEnd { onChange(model.endsAt) }
            if wasRunning && !model.isRunning { onComplete() }
        }
    }

    private var timerLabel: some View {
        HStack(spacing: 8) {
            Image(systemName: "timer")
            Text("Rest").fontWeight(.semibold)
            Text(Format.clock(model.remaining))
                .monospacedDigit()
                .accessibilityIdentifier("rest.remaining")
        }
    }

    private var timerButtons: some View {
        HStack(spacing: 8) {
            Button { model.add(30); onChange(model.endsAt) } label: {
                Text("+30s")
                    .padding(.horizontal, 12)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .background(CadenceTheme.raisedSurface, in: Capsule())
            .accessibilityIdentifier("rest.add30")
            Button { model.skip(); onChange(nil) } label: {
                Text("Skip")
                    .foregroundStyle(CadenceTheme.onAccent)
                    .padding(.horizontal, 12)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .background(CadenceTheme.accent, in: Capsule())
            .accessibilityIdentifier("rest.skip")
            .accessibilityHint("Ends rest immediately.")
        }
    }
}
