import SwiftUI
import CadenceCore
import CadenceFeatures
import CadenceWorkoutFeatures

/// Cladiron Watch v4 screen 098 — browse beyond recent lifts: frequent,
/// favorites and the curated Coach's Pick shortlist.
struct WatchExerciseBrowseView: View {
    let catalog: ExerciseCatalogSnapshot
    let onSelect: (ExerciseCatalogEntry) -> Void
    @Environment(\.dismiss) private var dismiss

    private var frequent: [ExerciseCatalogEntry] {
        let source = catalog.frequentlyUsed.isEmpty ? catalog.recent : catalog.frequentlyUsed
        return source.isEmpty ? catalog.popular : source
    }

    private var favorites: [ExerciseCatalogEntry] {
        catalog.entries.filter(\.isCustom)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                NavigationLink {
                    browseList(title: String(localized: "Frequent"), entries: frequent, emptyText: String(localized: "No recent lifts yet."))
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Frequent"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchExerciseBrowse.frequent")
                NavigationLink {
                    browseList(title: String(localized: "Favorites"), entries: favorites, emptyText: String(localized: "No favorite lifts yet."))
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Favorites"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchExerciseBrowse.favorites")
                NavigationLink {
                    browseList(title: String(localized: "Coach's Pick"), entries: catalog.popular,
                               emptyText: String(localized: "No picks available yet."))
                } label: {
                    WatchTitleSubtitleCard(title: String(localized: "Coach's Pick"), showsChevron: true)
                }
                .buttonStyle(.watchTap)
                .accessibilityIdentifier("watchExerciseBrowse.coach")
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchExerciseBrowse.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle("Browse")
        .accessibilityIdentifier("watchExerciseBrowse")
    }

    private func browseList(title: String, entries: [ExerciseCatalogEntry],
                            emptyText: String) -> some View {
        ScrollView {
            VStack(spacing: 6) {
                if entries.isEmpty {
                    Text(LocalizedStringKey(emptyText))
                        .watchBody()
                        .foregroundStyle(WatchTone.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(entries) { entry in
                    Button {
                        WatchHaptics.tap()
                        onSelect(entry)
                    } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.name.localizedExerciseName)
                                    .watchBodySemibold()
                                    .foregroundStyle(WatchTone.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                let muscle = WatchExerciseMuscleText.primary(for: entry)
                                if !muscle.isEmpty {
                                    Text(muscle)
                                        .watchCaption()
                                        .foregroundStyle(WatchTone.accent)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Image(systemName: "chevron.right")
                                .watchCaptionSemibold()
                                .foregroundStyle(WatchTone.secondary)
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(WatchTone.surface))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.watchTap)
                    .accessibilityIdentifier("watchExerciseBrowse.row.\(entry.id.uuidString)")
                }
                WatchBackButton { dismiss() }
                    .accessibilityIdentifier("watchExerciseBrowse.list.dismiss")
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
        }
        .background(WatchTone.canvas.ignoresSafeArea())
        .watchScreenTitle(verbatim: title)
    }
}
