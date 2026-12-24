import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// What the person already did today, directly under the date. Nothing shows
/// until something is finished. Its own view, so loading it never redraws Home.
struct HomeDoneTodaySection: View {
    struct RefreshKey: Equatable {
        let day: Date
        let history: HomeHistorySnapshot
    }

    let refreshKey: RefreshKey
    let onOpen: (WorkoutsTodayPresenter.HistoryRoute) -> Void

    @Environment(\.modelContext) private var context
    @State private var items: [HomeDoneTodayPresenter.Item] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !items.isEmpty {
                Text("Done today")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.success)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("home.doneToday.title")
                ForEach(items) { item in
                    if let route = item.route {
                        Button {
                            Haptics.selection()
                            onOpen(route)
                        } label: {
                            row(item)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(Text("Shows workout details"))
                    } else {
                        row(item)
                    }
                }
            }
        }
        // Same left edge as the date above and the card text below.
        .padding(.horizontal, CadenceTheme.cardInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.doneToday")
        .task(id: refreshKey) { await load() }
    }

    private func row(_ item: HomeDoneTodayPresenter.Item) -> some View {
        HStack(spacing: CadenceTheme.rowGap) {
            VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                Text(verbatim: item.title)
                    .cadenceFont(.bodySemibold)
                    .foregroundStyle(CadenceTheme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: item.detail)
                    .cadenceFont(.caption)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "checkmark.circle.fill")
                .cadenceFont(.title)
                .foregroundStyle(tint(item.kind))
                .accessibilityHidden(true)
            Image(systemName: "chevron.right")
                .cadenceFont(.captionSemibold)
                .foregroundStyle(CadenceTheme.textSecondary)
                .opacity(item.route == nil ? 0 : 1)
                .accessibilityHidden(true)
        }
        .frame(minHeight: CadenceTheme.rowMinHeight)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.doneToday.\(item.id.uuidString)")
    }

    private func tint(_ kind: HomeDoneTodayPresenter.Kind) -> Color {
        switch kind {
        case .strength: return CadenceTheme.strength
        case .cardio: return CadenceTheme.cardio
        case .mindfulness: return CadenceTheme.yoga
        }
    }

    /// Reads only records since midnight, off the main actor.
    private func load() async {
        let container = context.container
        let day = refreshKey.day
        let loaded = await Task.detached(priority: .userInitiated) {
            let background = ModelContext(container)
            let mindfulness = (try? background.fetch(FetchDescriptor<MindfulnessSession>(
                predicate: #Predicate { $0.start >= day }))) ?? []
            return HomeDoneTodayPresenter.items(
                sessions: (try? WorkoutRepository.sessions(since: day, in: background)) ?? [],
                cardio: (try? WorkoutRepository.cardio(since: day, in: background)) ?? [],
                mindfulness: mindfulness)
        }.value
        guard !Task.isCancelled else { return }
        items = loaded
    }
}
