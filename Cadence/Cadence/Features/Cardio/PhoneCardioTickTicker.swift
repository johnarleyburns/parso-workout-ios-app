import SwiftUI
import Combine

/// A tiny leaf timer for live cardio screens. The 1 s publisher lives here so
/// ticking never invalidates a large parent body; the callback may mutate
/// scoped model/recorder state while only the leaf views observing those
/// values redraw.
struct PhoneCardioTickTicker: View {
    let onTick: () -> Void
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onReceive(timer) { _ in onTick() }
    }
}
