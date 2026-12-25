import SwiftUI
import WatchConnectivity

enum WatchAppVersion {
    static let shortVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
        ?? String(localized: "Unknown")
    static let build = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
        ?? String(localized: "Unknown")
    static let bundleID = Bundle.main.bundleIdentifier ?? String(localized: "Unknown")
    static let display = "\(shortVersion) (\(build))"
}

/// Version, build and phone-connection details. The rightmost top-level page of
/// the launcher, and also reachable from Settings.
struct WatchAboutView: View {
    /// A launcher page has nothing to go back to.
    var isTopLevel = false

    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                WatchTitleSubtitleCard(title: "Cladiron", subtitle: String(localized: "Watch app"))
                WatchTitleSubtitleCard(title: String(localized: "Version"), subtitle: WatchAppVersion.shortVersion)
                    .accessibilityIdentifier("watch.about.version")
                WatchTitleSubtitleCard(title: String(localized: "Build"), subtitle: WatchAppVersion.build)
                    .accessibilityIdentifier("watch.about.build")
                WatchTitleSubtitleCard(title: String(localized: "Bundle ID"), subtitle: WatchAppVersion.bundleID)

                Text("Phone connection")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .padding(.top, 2)
                WatchTitleSubtitleCard(title: "WatchConnectivity", subtitle: connectivityState)
                WatchTitleSubtitleCard(title: String(localized: "Phone reachability"), subtitle: reachabilityState)
                WatchTitleSubtitleCard(
                    title: String(localized: "Sync status"),
                    subtitle: watchManager.phoneSyncState.settingsText(lastSyncAt: watchManager.lastPhoneSyncAt))
                WatchTitleSubtitleCard(title: String(localized: "Last sync"), subtitle: syncDateText)
                if let error = watchManager.lastPhoneSyncError, !error.isEmpty {
                    WatchTitleSubtitleCard(title: String(localized: "Last sync error"),
                                           subtitle: error,
                                           titleColor: .red)
                }
                Text("The version and build above identify the Watch binary currently installed. Phone reachability must say Reachable before Sync now can send a live request.")
                    .watchCaption()
                    .foregroundStyle(WatchTone.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !isTopLevel {
                    WatchBackButton { dismiss() }
                        .accessibilityIdentifier("watch.about.dismiss")
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("About", showsBack: !isTopLevel)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("watch.about.screen")
    }

    private var connectivityState: String {
        guard let session = watchManager.wcSession else { return String(localized: "Unsupported") }
        switch session.activationState {
        case .activated: return String(localized: "Activated")
        case .inactive: return String(localized: "Inactive")
        case .notActivated: return String(localized: "Not activated")
        @unknown default: return String(localized: "Unknown")
        }
    }

    private var reachabilityState: String {
        guard let session = watchManager.wcSession,
              session.activationState == .activated else { return String(localized: "Unavailable") }
        return session.isReachable ? String(localized: "Reachable") : String(localized: "Not reachable")
    }

    private var syncDateText: String {
        guard let date = watchManager.lastPhoneSyncAt else { return String(localized: "Never") }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    private func aboutRow(_ title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
            Spacer(minLength: 8)
            Text(value)
                .watchCaption()
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}
