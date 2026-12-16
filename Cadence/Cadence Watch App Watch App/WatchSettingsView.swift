import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §4 — Settings (⚙︎ on Today): everything that used to crowd the launcher.
/// HR source, units, spoken cues, phone sync status/retry, About.
struct WatchSettingsView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchAppSettings

    var body: some View {
        List {
            Section {
                NavigationLink { HRSettingsView() } label: {
                    Label("Heart-rate source", systemImage: "heart.fill")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                NavigationLink { WatchUnitsView(appSettings: watchAppSettings) } label: {
                    Label("Units", systemImage: "scalemass")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                Toggle("Spoken workout cues", isOn: Binding(
                    get: { watchAppSettings.spokenCues },
                    set: { watchAppSettings.spokenCues = $0 }))
                    .frame(minHeight: 44)
                    .tint(WatchTone.accent)
                    .accessibilityIdentifier("watch.settings.spokenCues")
            }

            Section("Phone Sync") {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Image(systemName: "iphone.and.arrow.forward")
                        Text("Status").fontWeight(.bold)
                        Spacer()
                        if watchManager.phoneSyncState.isInProgress { ProgressView().controlSize(.mini) }
                    }
                    Text(watchManager.phoneSyncState.settingsText(lastSyncAt: watchManager.lastPhoneSyncAt))
                        .font(WatchType.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Label("Last sync", systemImage: "clock.arrow.2.circlepath").fontWeight(.bold)
                    Text(WatchSync.Status.lastSyncText(watchManager.lastPhoneSyncAt))
                        .font(WatchType.caption).foregroundStyle(.secondary)
                }
                Button {
                    watchManager.requestSettingsSync()
                } label: {
                    Label(watchManager.phoneSyncState.isFailure ? "Retry sync" : "Sync now",
                          systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(watchManager.phoneSyncState.isInProgress)
                .accessibilityIdentifier("watch.phoneSync.retry")
            }

            Section {
                NavigationLink { WatchAboutView() } label: {
                    Label("About", systemImage: "info.circle")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .accessibilityIdentifier("watch.about")
            }
        }
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Settings")
    }
}

/// What Quick Talk heard (text and confidence only — never audio), newest first, with Clear.

/// §5 T4 — Cardio: the four most-started kinds as tiles (learned order), the rest under More.
struct WatchCardioPickerView: View {
    let types: [CardioType]
    let destination: (CardioType) -> AnyView
    var onSuggest: ((CardioSuggestion) -> Void)? = nil
    private static let countsKey = "watch.cardio.startCounts"
    @State private var selected: CardioType?

    var body: some View {
        let order = WatchCardioTileOrder.ordered(types.map(\.rawValue), counts: Self.counts())
        let tiles = order.tiles.compactMap(CardioType.init(rawValue:))
        let more = order.more.compactMap(CardioType.init(rawValue:))
        List {
            if let onSuggest {
                NavigationLink {
                    WatchCardioSuggestReviewView(onStart: onSuggest)
                } label: {
                    Label("Personalized", systemImage: "sparkles")
                }
                .accessibilityIdentifier("watchCardio.suggest")
                .accessibilityHint("Shows the personalized cardio workout from your iPhone")
            }
            // Buttons, not links: several links in one List row activate together.
            ForEach(Array(stride(from: 0, to: tiles.count, by: 2)), id: \.self) { index in
                let second = index + 1 < tiles.count ? tiles[index + 1] : nil
                tileRow(tiles[index], second)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 1, leading: 4, bottom: 1, trailing: 4))
            }
            if !more.isEmpty {
                Section("More") {
                    ForEach(more, id: \.self) { type in
                        NavigationLink { destination(type).onAppear { Self.record(type) } } label: {
                            Label(type.displayName, systemImage: type.symbol)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        }
                        .foregroundStyle(WatchTone.primary)
                        .accessibilityIdentifier("watch.cardio.\(type.rawValue)")
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .navigationTitle("Cardio")
        .navigationDestination(item: $selected) { type in destination(type).onAppear { Self.record(type) } }
    }

    private func tileRow(_ first: CardioType, _ second: CardioType?) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 6) {
                tile(first, fillsWidth: false)
                if let second { tile(second, fillsWidth: false) }
            }
            VStack(spacing: 6) {
                tile(first, fillsWidth: true)
                if let second { tile(second, fillsWidth: true) }
            }
        }
    }

    private func tile(_ type: CardioType, fillsWidth: Bool) -> some View {
        Button { selected = type } label: {
            VStack(spacing: 3) {
                Image(systemName: type.symbol)
                    .font(WatchType.title)
                    .foregroundStyle(WatchTone.cardio)
                Text(type.displayName)
                    .font(WatchType.captionSemibold)
                    .foregroundStyle(WatchTone.primary)
                    .lineLimit(fillsWidth ? 2 : 1)
                    .fixedSize(horizontal: !fillsWidth, vertical: true)
            }
            .frame(minWidth: fillsWidth ? nil : 64,
                   maxWidth: fillsWidth ? .infinity : nil,
                   minHeight: 54)
            .padding(.horizontal, 4)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(WatchTone.surfaceRaised))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("watch.cardio.\(type.rawValue)")
    }

    private static func counts() -> [String: Int] {
        UserDefaults.standard.dictionary(forKey: countsKey) as? [String: Int] ?? [:]
    }

    private static func record(_ type: CardioType) {
        var counts = counts()
        counts[type.rawValue, default: 0] += 1
        UserDefaults.standard.set(counts, forKey: countsKey)
    }
}
