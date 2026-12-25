import SwiftUI

/// Cladiron Watch v4 screen 062 — water lock instructions before entering pool.
struct WatchSwimHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    WatchTitleSubtitleCard(title: String(localized: "Water Lock"), subtitle: String(localized: "Starts with swim"))
                    WatchTitleSubtitleCard(title: String(localized: "To unlock"), subtitle: String(localized: "Hold the Crown"))
                    Button {
                        WatchHaptics.tap()
                        dismiss()
                    } label: {
                        WatchTitleSubtitleCard(title: String(localized: "Done"), showsChevron: true)
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watch.swimHelp.done")

                    Text("Water lock turns on after the swim starts. Press and hold the Digital Crown to unlock and eject water, then pause or end the swim.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Raise your wrist to see swim metrics. Unlock the watch before starting and wear the band snugly so the sensor stays against your skin.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("If a passcode appears, watchOS has security-locked the watch. Cladiron cannot unlock it. Check band fit, Wake on Wrist Raise, and Settings → General → Return to Clock → Cladiron → Return to App during workouts.")
                        .watchCaption()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Link("Apple Watch wrist detection help", destination: URL(string: "https://support.apple.com/en-us/111819")!)
                        .watchCaptionSemibold()
                        .foregroundStyle(WatchTone.accent)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 6)
            }
            .background(WatchTone.canvas.ignoresSafeArea())
            .watchScreenTitle("Swim help")
        }
    }
}
