import SwiftUI
import Combine

/// A "get ready" countdown shown before a workout begins (default 10 s, settable
/// down or to 0 to disable). The last three seconds tick, in step with the number
/// on screen; the start alert belongs to the workout that follows. Skip starts at once.
struct PreWorkoutCountdownView: View {
    let seconds: Int
    let soundsEnabled: Bool
    let onStart: () -> Void
    let onCancel: () -> Void

    @State private var remaining: Int
    @State private var scale = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var paused = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(seconds: Int, soundsEnabled: Bool = false,
         onStart: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.seconds = seconds
        self.soundsEnabled = soundsEnabled
        self.onStart = onStart
        self.onCancel = onCancel
        _remaining = State(initialValue: max(0, seconds))
    }

    var body: some View {
        ZStack {
            CadenceTheme.groupedSurface.ignoresSafeArea()
            VStack(spacing: CadenceTheme.sectionSpacing) {
                Spacer(minLength: 0)
                Text("Get Ready")
                    .cadenceFont(.title)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                CadenceMetricText(text: "\(remaining)")
                    .foregroundStyle(CadenceTheme.accentText)
                    .contentTransition(.numericText())
                    .scaleEffect(scale)
                    .accessibilityIdentifier("countdown.remaining")
                Spacer(minLength: 0)
                HStack(spacing: CadenceTheme.bottomBarGap) {
                    Button {
                        paused.toggle()
                    } label: {
                        Label(paused ? "Resume" : "Pause",
                              systemImage: paused ? "play.fill" : "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadenceSecondaryButtonStyle())
                    .accessibilityIdentifier("countdown.pause")

                    Button {
                        onStart()
                    } label: {
                        Label("Skip", systemImage: "forward.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CadencePrimaryButtonStyle())
                    .accessibilityIdentifier("countdown.skip")
                }
                Button("Cancel") { onCancel() }
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.accentText)
                    .frame(minHeight: CadenceTheme.hitTarget)
                    .accessibilityIdentifier("countdown.cancel")
                    .padding(.bottom)
            }
            .padding(.horizontal, CadenceTheme.pagePaddingCompact)
        }
        // Part of the workout start sequence — no auto-lock (Phase 1c).
        .keepAwake()
        .onAppear { if remaining <= 0 { onStart() } }
        .onReceive(tick) { _ in
            guard !paused, remaining > 0 else { return }
            if !reduceMotion {
                withAnimation(.easeOut(duration: 0.16)) { scale = 1.08 }
                withAnimation(.easeOut(duration: 0.16).delay(0.16)) { scale = 1.0 }
            }
            remaining -= 1
            if (1...3).contains(remaining) { WorkoutCues.countdownTick(enabled: soundsEnabled) }
            if remaining <= 0 { onStart() }
        }
    }
}
