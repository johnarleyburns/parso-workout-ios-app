import SwiftUI
import CadenceCore
import CadenceWorkoutFeatures

/// Above Start on a cardio start page: uses a Bluetooth chest strap instead of
/// the wrist. Tap again to go back to the Watch. The choice stays as it was left.
struct WatchStrapRow: View {
    @Environment(WatchWorkoutManager.self) private var watchManager

    var body: some View {
        let state = watchManager.bleState
        let link = WatchStrapPolicy.link(source: watchManager.hrSource,
                                         isStrapConnected: state == .connected,
                                         isLost: state == .disconnected)
        Button {
            WatchHaptics.tap()
            watchManager.toggleStrapOnStartPage()
        } label: {
            WatchTitleSubtitleCard(
                title: link == .off ? String(localized: "Connect strap") : String(localized: "Chest strap"),
                subtitle: subtitle(link),
                fill: link == .off ? WatchTone.surface : WatchTone.accentSoft,
                showsCheck: link == .connected,
                titleColor: link == .off ? WatchTone.primary : WatchTone.accent)
        }
        .buttonStyle(.watchTap)
        .accessibilityAddTraits(link == .off ? [] : .isSelected)
        .accessibilityIdentifier("watch.cardio.strap")
        .onAppear { watchManager.strapPageAppeared() }
        .onDisappear { watchManager.strapPageDisappeared() }
    }

    private func subtitle(_ link: WatchStrapPolicy.Link) -> String {
        switch link {
        case .off: return String(localized: "Using Apple Watch")
        case .searching: return String(localized: "Scanning...")
        case .connected: return String(localized: "Connected")
        case .disconnected: return String(localized: "Disconnected")
        }
    }
}
