import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

struct WatchCardioControlsView: View {
    let isSwim: Bool
    let isPaused: Bool
    let automaticallyTracksLaps: Bool
    let onEnd: () -> Void
    let onPause: () -> Void
    let onLock: () -> Void
    let onLap: () -> Void

    init(isSwim: Bool, isPaused: Bool = false, automaticallyTracksLaps: Bool = false, onEnd: @escaping () -> Void,
         onPause: @escaping () -> Void, onLock: @escaping () -> Void, onLap: @escaping () -> Void) {
        self.isSwim = isSwim
        self.isPaused = isPaused
        self.automaticallyTracksLaps = automaticallyTracksLaps
        self.onEnd = onEnd
        self.onPause = onPause
        self.onLock = onLock
        self.onLap = onLap
    }

    /// I2 — Controls page, the same tiles as strength and intervals (red End, surface others).
    var body: some View {
        VStack(spacing: 6) {
            pair(
                controlButton(isPaused ? "Resume" : "Pause", isPaused ? "play.fill" : "pause.fill",
                              tint: .yellow,
                              identifier: "watchCardio.pause", action: onPause),
                controlButton("End", "stop.fill", isDestructive: true,
                              identifier: "watchCardio.end", action: onEnd))
            pair(
                controlButton("Water Lock", "drop.fill", identifier: "watchCardio.lock", action: onLock),
                fourthControl)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private var fourthControl: some View {
        if automaticallyTracksLaps {
            infoLabel("Auto laps", systemImage: "figure.pool.swim")
        } else if isSwim {
            infoLabel("GPS distance", systemImage: "location.fill")
        } else {
            controlButton("Lap", "plus", identifier: "watchCardio.lap", action: onLap)
        }
    }

    private func pair<First: View, Second: View>(_ first: First, _ second: Second) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 6) {
                first
                second
            }
            VStack(spacing: 6) {
                first
                second
            }
        }
    }

    private func infoLabel(_ label: LocalizedStringKey, systemImage: String) -> some View {
        Label(label, systemImage: systemImage)
            .font(WatchType.caption)
            .foregroundStyle(WatchTone.secondary)
            .frame(maxWidth: .infinity, minHeight: 62)
    }

    private func controlButton(_ label: LocalizedStringKey, _ icon: String, isDestructive: Bool = false,
                               tint: Color = .primary,
                               identifier: String, action: @escaping () -> Void) -> some View {
        Button(role: isDestructive ? .destructive : nil) {
            WatchHaptics.tap()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(WatchType.title)
                Text(label).font(WatchType.captionSemibold).multilineTextAlignment(.center)
            }
            .foregroundStyle(isDestructive ? Color.red : tint)
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isDestructive ? Color.red.opacity(0.18) : WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
