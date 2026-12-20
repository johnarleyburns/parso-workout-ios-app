import SwiftUI
import Combine

/// Owns the 5-second idle/HR heartbeat timer in a tiny leaf view so ticking
/// never invalidates the large SessionView body.
struct SessionIdleTicker: View {
    let onTick: () -> Void
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .onReceive(timer) { _ in onTick() }
    }
}
