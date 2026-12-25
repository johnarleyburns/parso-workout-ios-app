import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Watch redesign §4 — Settings (⚙︎ on Today): everything that used to crowd the launcher.
/// HR source, units, spoken cues, phone sync status/retry, About.
struct WatchSettingsView: View {
    @Environment(WatchWorkoutManager.self) private var watchManager
    @Environment(AppSettings.self) private var watchAppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                NavigationLink { HRSettingsView() } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Heart rate"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.settings.heartRate")
                NavigationLink { WatchUnitsView(appSettings: watchAppSettings) } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Units"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.settings.units")
                Button {
                    WatchHaptics.tap()
                    watchAppSettings.spokenCues.toggle()
                } label: {
                    WatchTitleSubtitleCard(
                        title: String(localized: "Spoken cues"),
                        subtitle: watchAppSettings.spokenCues ? String(localized: "On") : String(localized: "Off"))
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.settings.spokenCues")
                Button {
                    WatchHaptics.tap()
                    ActivityPreferences.shared.splitCues.toggle()
                } label: {
                    WatchTitleSubtitleCard(
                        title: watchAppSettings.distanceUnit == .miles ? String(localized: "Mile alerts") : String(localized: "Kilometer alerts"),
                        subtitle: ActivityPreferences.shared.splitCues ? String(localized: "On") : String(localized: "Off"))
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.settings.splitCues")
                Button {
                    WatchHaptics.tap()
                    watchAppSettings.showStrengthEffort.toggle()
                } label: {
                    WatchTitleSubtitleCard(
                        title: String(localized: "Show RPE/RIR"),
                        subtitle: watchAppSettings.showStrengthEffort
                            ? String(localized: "On") : String(localized: "Off"))
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.settings.showEffort")

                Text("Phone sync")
                    .watchCaptionSemibold()
                    .foregroundStyle(WatchTone.secondary)
                    .padding(.top, 2)
                WatchTitleSubtitleCard(
                    title: String(localized: "Status"),
                    subtitle: watchManager.phoneSyncState.settingsText(lastSyncAt: watchManager.lastPhoneSyncAt))
                WatchTitleSubtitleCard(
                    title: String(localized: "Last sync"),
                    subtitle: WatchSync.Status.lastSyncText(watchManager.lastPhoneSyncAt))
                Button {
                    watchManager.requestSettingsSync()
                } label: {
                    Text(watchManager.phoneSyncState.isFailure
                         ? String(localized: "Retry sync") : String(localized: "Sync now"))
                        .watchBodyBold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(WatchPillStyle(kind: .secondary))
                .disabled(watchManager.phoneSyncState.isInProgress)
                .accessibilityIdentifier("watch.phoneSync.retry")

                NavigationLink { WatchAboutView() } label: {
                    WatchTitleSubtitleCard(title: String(localized: "About"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watch.about")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchSettings.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Settings")
    }
}

/// What Quick Talk heard (text and confidence only — never audio), newest first, with Clear.

/// §5 T4 — Cardio: the four most-started kinds as tiles (learned order), the rest under More.
struct WatchCardioPickerView: View {
    let types: [CardioType]
    let destination: (CardioType) -> AnyView
    var onSuggest: ((CardioSuggestion) -> Void)? = nil
    private static let countsKey = "watch.cardio.startCounts"
    @Environment(\.dismiss) private var dismiss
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
            WatchBackButton { dismiss() }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 4))
                .accessibilityIdentifier("watchCardioPicker.dismiss")
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Cardio")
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
                    .watchTitle()
                    .foregroundStyle(WatchTone.cardio)
                Text(type.displayName)
                    .watchCaptionSemibold()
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
        .buttonStyle(.watchTap)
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
