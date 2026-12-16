import SwiftUI
import Combine

/// A "get ready" countdown shown before a workout begins (default 30s, settable
/// down or to 0 to disable). One prominent value, context, and existing controls.
struct PreWorkoutCountdownView: View {
    let seconds: Int
    let onStart: () -> Void
    let onCancel: () -> Void

    @State private var remaining: Int
    @State private var scale = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var paused = false
    @State private var showSkipConfirmation = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(seconds: Int, onStart: @escaping () -> Void, onCancel: @escaping () -> Void) {
        self.seconds = seconds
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
                        showSkipConfirmation = true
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
        .confirmationDialog("Skip countdown?", isPresented: $showSkipConfirmation, titleVisibility: .visible) {
            Button("Skip", role: .destructive) { onStart() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Start workout immediately.")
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
            if remaining <= 0 { onStart() }
        }
    }
}
