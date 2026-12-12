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
                    .font(CadenceType.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("rest.nextUp")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .cadenceGlass(in: Capsule(), fallback: .thinMaterial)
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
            model.tick()
            onChange(model.endsAt)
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
            Button("+30s") { model.add(30); onChange(model.endsAt) }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .lineLimit(1).fixedSize()
                .accessibilityIdentifier("rest.add30")
            Button("Skip") { model.skip(); onChange(nil) }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .lineLimit(1).fixedSize()
                .frame(minWidth: 56)
                .accessibilityIdentifier("rest.skip")
                .accessibilityHint("Ends rest immediately.")
        }
    }
}
