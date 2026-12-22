import SwiftUI

/// Cladiron Watch v4 screen 046 — the chosen sport and mode stay visible while
/// the tracker connects; the live pager replaces this once the session is ready.
struct WatchCardioStartingView: View {
    let sport: String
    let mode: String

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack(spacing: 7) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(WatchTone.cardio.opacity(index == 1 ? 0.6 : 1))
                            .frame(width: 8, height: 8)
                    }
                }
                .accessibilityHidden(true)
                Text("Starting \(sport.lowercased())")
                    .watchTitle()
                    .foregroundStyle(WatchTone.primary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(mode)
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(ticker: sport, showsBack: false)
        .accessibilityIdentifier("watch.cardio.starting")
    }
}
