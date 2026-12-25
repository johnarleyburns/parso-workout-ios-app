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
        ScrollView {
            VStack(spacing: 6) {
                pair(
                    controlButton(isPaused ? "Resume" : "Pause", isPaused ? "play.fill" : "pause.fill",
                                  iconTint: WatchTone.intervals,
                                  identifier: "watchCardio.pause", action: onPause),
                    controlButton("End", "stop.fill", isDestructive: true, iconTint: WatchTone.heart,
                                  identifier: "watchCardio.end", action: onEnd))
                pair(
                    controlButton("Water Lock", "drop.fill", iconTint: WatchTone.cardio,
                                  identifier: "watchCardio.lock", action: onLock),
                    fourthControl)
            }
            .padding(.horizontal, 8)
            .padding(.top, 12)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Controls", showsBack: false)
    }

    @ViewBuilder
    private var fourthControl: some View {
        if automaticallyTracksLaps {
            infoLabel("Auto laps", systemImage: "figure.pool.swim")
        } else if isSwim {
            infoLabel("GPS distance", systemImage: "location.fill")
        } else {
            controlButton("Lap", "plus", iconTint: WatchTone.accent,
                          identifier: "watchCardio.lap", action: onLap)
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
            .watchBodyBold()
            .foregroundStyle(WatchTone.secondary)
            .frame(maxWidth: .infinity, minHeight: 62)
    }

    private func controlButton(_ label: LocalizedStringKey, _ icon: String, isDestructive: Bool = false,
                               iconTint: Color = WatchTone.primary,
                               identifier: String, action: @escaping () -> Void) -> some View {
        Button(role: isDestructive ? .destructive : nil) {
            WatchHaptics.tap()
            action()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .watchTitle()
                    .foregroundStyle(iconTint)
                Text(label)
                    .watchBodyBold()
                    .foregroundStyle(WatchTone.primary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(WatchTone.surface))
            .contentShape(Rectangle())
        }
        .buttonStyle(.watchTap)
        .accessibilityIdentifier(identifier)
    }
}
