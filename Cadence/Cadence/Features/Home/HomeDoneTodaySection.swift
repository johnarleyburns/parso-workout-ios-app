import SwiftUI
import SwiftData
import CadenceCore
import CadenceFeatures
import CadencePhoneFeatures

/// What the person already did today, directly under the date. Nothing shows
/// until something is finished; one workout is shown, several start folded. Its own view, so loading it never redraws Home.
struct HomeDoneTodaySection: View {
    struct RefreshKey: Equatable {
        let day: Date
        let history: HomeHistorySnapshot
    }

    let refreshKey: RefreshKey
    let onOpen: (HomeDoneTodayPresenter.Item) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var items: [HomeDoneTodayPresenter.Item] = []
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !items.isEmpty {
                if HomeDoneTodayPresenter.isCollapsible(items) {
                    disclosure
                } else {
                    title
                }
                ForEach(HomeDoneTodayPresenter.visible(items, expanded: expanded)) { item in
                    Button {
                        Haptics.selection()
                        onOpen(item)
                    } label: {
                        row(item)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("Shows workout details"))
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

    private var title: some View {
        Text("Done today")
            .cadenceFont(.captionSemibold)
            .foregroundStyle(CadenceTheme.success)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("home.doneToday.title")
    }

    private var disclosure: some View {
        Button {
            Haptics.selection()
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.18)) { expanded.toggle() }
        } label: {
            HStack(spacing: CadenceTheme.rowGap) {
                VStack(alignment: .leading, spacing: CadenceTheme.rowTextGap) {
                    title
                    Text("\(items.count) workouts")
                        .cadenceFont(.bodySemibold)
                        .foregroundStyle(CadenceTheme.textPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .cadenceFont(.captionSemibold)
                    .foregroundStyle(CadenceTheme.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: CadenceTheme.rowMinHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(expanded ? LocalizedStringKey("Expanded") : LocalizedStringKey("Collapsed")))
        .accessibilityIdentifier("home.doneToday.toggle")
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
